using System.Collections.Generic;
using UnityEngine;

namespace HeyLoser
{
    /// <summary>
    /// 대형 관중석 연출 컨트롤러 — 수백~수천 명의 관객을 GPU 인스턴싱(Graphics.DrawMeshInstanced)으로
    /// 한 번에 그리고, 경기 내내 들썩들썩 점프시킨다. (결승선에 가까울수록 점프 폭·속도가 최대 2배)
    ///
    ///  · 관중: 색상별 머티리얼 8종 × 저폴리 인물 메시(몸통 + 머리)를 인스턴싱 → 드로우콜 8개
    ///  · 카메라 플래시: 풀링된 쿼드 18개가 관중석 곳곳에서 무작위로 "번쩍" (점광원 1개와 동기화)
    ///  · 응원 깃발/배너: RaceTrackBuilder 가 만든 FlagRoot 들을 흔들어 준다 (흔들림 속도도 excitement 연동)
    /// </summary>
    [DisallowMultipleComponent]
    public class CrowdStandsController : MonoBehaviour
    {
        public struct Spawn
        {
            public Vector3 pos;
            public float yaw;
            public int color;
            public float energy;   // 0.7 ~ 1.3 개인별 들뜸 정도
            public float scale;
        }

        private struct Spec
        {
            public Vector3 pos;
            public Quaternion rot;
            public float phase;
            public float energy;
            public float scale;
            public int color;
        }

        [Header("연결")]
        public Transform cameraTransform;
        public Material[] crowdMaterials;      // 색상별 (enableInstancing = true)
        public Material flashMaterial;
        public Mesh spectatorMesh;
        public Transform[] flagRoots;           // 흔들 깃발 피벗들

        [Header("외부 3D 관중 에셋 훅 (선택)")]
        [Tooltip("Asset Store/Kenney 등 무료 3D 관중 모델의 Animator — 파라미터(기본 'Excitement', 0~1)로 들뜸 정도를 넘겨줍니다")] public Animator crowdAnimator;
        public string excitementParam = "Excitement";

        [Header("점프 연출")]
        [Range(0f, 1f)] public float excitement = 0.35f;
        public float baseJumpAmp = 0.16f;        // 기본 점프 높이(m)
        public float baseJumpFreq = 1.7f;        // 기본 점프 주기(Hz)
        [Tooltip("excitement 1일 때 점프 폭·속도 배수 (1 = 2배)")] public float finishBoost = 1.0f;
        public float flashBaseInterval = 0.28f;

        public int TotalSpectators { get; private set; }

        private Spec[] _specs;
        private Matrix4x4[][] _matrices;
        private int[] _counts;
        private Material[] _mats;
        private bool _ready;

        private Transform[] _flashes;
        private float[] _flashLife;
        private Vector3[] _flashBaseScale;
        private float _flashTimer = 0.4f;
        private Light _flashLight;
        private System.Random _rng;
        private int _flashCursor;

        /// <summary>관중 스폰 목록으로 초기화. (RaceTrackBuilder 가 호출)</summary>
        public void Initialize(Spawn[] spawns, Material[] colors, Material flashMat, Mesh personMesh, Transform cam, Transform[] flags)
        {
            cameraTransform = cam;
            crowdMaterials = colors;
            flashMaterial = flashMat;
            spectatorMesh = personMesh;
            flagRoots = flags;
            _rng = new System.Random(20261226);

            List<Spec> list = new List<Spec>(spawns.Length);
            for (int i = 0; i < spawns.Length; i++)
            {
                Spawn s = spawns[i];
                Spec sp = new Spec();
                sp.pos = s.pos;
                sp.rot = Quaternion.Euler(0f, s.yaw, 0f);
                sp.phase = (float)(_rng.NextDouble() * Mathf.PI * 2f);
                sp.energy = s.energy;
                sp.scale = s.scale;
                sp.color = s.color;
                list.Add(sp);
            }
            _specs = list.ToArray();
            TotalSpectators = _specs.Length;

            int colorCount = colors != null ? colors.Length : 1;
            _counts = new int[Mathf.Max(1, colorCount)];
            for (int i = 0; i < _specs.Length; i++)
            {
                int c = _specs[i].color % _counts.Length;
                if (c < 0) c += _counts.Length;
                _specs[i].color = c;
                _counts[c]++;
            }
            _mats = new Material[_counts.Length];
            _matrices = new Matrix4x4[_counts.Length][];
            int[] cursor = new int[_counts.Length];
            for (int c = 0; c < _counts.Length; c++)
            {
                _matrices[c] = new Matrix4x4[_counts[c]];
                _mats[c] = (colors != null && c < colors.Length) ? colors[c] : null;
            }

            // 색상별 인스턴스 배열 채우기 (매 프레임 갱신)
            for (int i = 0; i < _specs.Length; i++)
            {
                int c = _specs[i].color;
                _matrices[c][cursor[c]] = BuildMatrix(_specs[i], 0f, 0f);
                cursor[c]++;
            }

            BuildFlashes(18);
            _ready = true;
        }

        private Matrix4x4 BuildMatrix(Spec sp, float yOffset, float sway)
        {
            Quaternion q = sp.rot * Quaternion.Euler(0f, 0f, sway);
            Vector3 p = sp.pos;
            p.y += yOffset;
            return Matrix4x4.TRS(p, q, new Vector3(sp.scale, sp.scale, sp.scale));
        }

        private void BuildFlashes(int count)
        {
            _flashes = new Transform[count];
            _flashLife = new float[count];
            _flashBaseScale = new Vector3[count];
            if (flashMaterial == null) return;
            Transform parent = transform;
            for (int i = 0; i < count; i++)
            {
                GameObject go = GameObject.CreatePrimitive(PrimitiveType.Quad);
                go.name = "CrowdFlash_" + i;
                DestroyCollider(go);
                go.transform.SetParent(parent, false);
                MeshRenderer mr = go.GetComponent<MeshRenderer>();
                mr.sharedMaterial = flashMaterial;
                mr.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                mr.receiveShadows = false;
                go.SetActive(false);
                _flashes[i] = go.transform;
            }
            GameObject lgo = new GameObject("CrowdFlashLight");
            lgo.transform.SetParent(parent, false);
            _flashLight = lgo.AddComponent<Light>();
            _flashLight.type = LightType.Point;
            _flashLight.range = 16f;
            _flashLight.intensity = 0f;
            _flashLight.color = new Color(1f, 0.97f, 0.85f);
            _flashLight.enabled = false;
        }

        public static void DestroyCollider(GameObject go)
        {
            Collider c = go.GetComponent<Collider>();
            if (c != null)
            {
                if (Application.isPlaying) Object.Destroy(c); else Object.DestroyImmediate(c);
            }
        }

        /// <summary>0(차분) ~ 1(결승선 직전 최고조). RaceGameManager 가 매 프레임 호출.</summary>
        public void SetExcitement(float value01)
        {
            excitement = Mathf.Clamp01(value01);
        }

        private void Update()
        {
            if (!_ready) return;
            float t = Time.time;
            float E = Mathf.Clamp01(excitement);
            float boost = 1f + finishBoost * E;                       // E=1 → 2배
            float amp = baseJumpAmp * boost;
            float freq = baseJumpFreq * boost;

            // ── 관중 점프 (인스턴스 행렬 갱신) ──────────────────────
            int[] cursor = new int[_counts.Length];
            for (int i = 0; i < _specs.Length; i++)
            {
                Spec sp = _specs[i];
                float w = freq * sp.energy;
                float jump = Mathf.Abs(Mathf.Sin(t * w * Mathf.PI * 0.5f + sp.phase));
                jump = jump * jump * amp * sp.energy;                 // 위로 튀는 느낌
                float sway = Mathf.Sin(t * 2.1f * sp.energy + sp.phase) * (3f + 7f * E);
                int c = sp.color;
                _matrices[c][cursor[c]] = BuildMatrix(sp, jump, sway);
                cursor[c]++;
            }
            if (spectatorMesh != null && crowdMaterials != null)
            {
                for (int c = 0; c < _counts.Length; c++)
                {
                    if (_mats[c] == null || _counts[c] == 0) continue;
                    Graphics.DrawMeshInstanced(spectatorMesh, 0, _mats[c], _matrices[c], _counts[c]);
                }
            }

            // ── 카메라 플래시 ─────────────────────────────────────
            if (_flashes != null && flashMaterial != null)
            {
                _flashTimer -= Time.deltaTime * (1f + E * 0.8f);
                if (_flashTimer <= 0f && _specs.Length > 0)
                {
                    _flashTimer = flashBaseInterval * (0.6f + (float)_rng.NextDouble() * 1.2f);
                    int idx = _flashCursor % _flashes.Length;
                    _flashCursor++;
                    // 카메라 근처 관중 위주로 고르되, 가끔 전체에서
                    float focusZ = cameraTransform != null ? cameraTransform.position.z : 500f;
                    int pick = _rng.Next(0, _specs.Length);
                    if (_rng.NextDouble() < 0.7)
                    {
                        for (int tries = 0; tries < 6; tries++)
                        {
                            int cand = _rng.Next(0, _specs.Length);
                            if (Mathf.Abs(_specs[cand].pos.z - focusZ) < 90f) { pick = cand; break; }
                        }
                    }
                    Spec sp = _specs[pick];
                    Transform f = _flashes[idx];
                    f.position = sp.pos + new Vector3(0f, 1.9f, 0f);
                    float sc = 0.9f + (float)_rng.NextDouble() * 0.9f;
                    f.localScale = new Vector3(sc, sc, sc);
                    _flashBaseScale[idx] = f.localScale;
                    f.gameObject.SetActive(true);
                    _flashLife[idx] = 0.07f + (float)_rng.NextDouble() * 0.08f;
                    if (_flashLight != null)
                    {
                        _flashLight.transform.position = sp.pos + new Vector3(0f, 2.4f, 0f);
                        _flashLight.intensity = 2.6f;
                        _flashLight.enabled = true;
                    }
                }
                for (int i = 0; i < _flashes.Length; i++)
                {
                    if (!_flashes[i].gameObject.activeSelf) continue;
                    _flashLife[i] -= Time.deltaTime;
                    if (_flashLife[i] <= 0f) _flashes[i].gameObject.SetActive(false);
                    else if (cameraTransform != null) _flashes[i].rotation = cameraTransform.rotation;
                }
                if (_flashLight != null && _flashLight.enabled)
                {
                    _flashLight.intensity -= Time.deltaTime * 40f;
                    if (_flashLight.intensity <= 0f) { _flashLight.intensity = 0f; _flashLight.enabled = false; }
                }
            }

            // ── 외부 3D 관중 에셋 Animator 훅 (연결돼 있을 때만) ──
            if (crowdAnimator != null)
            {
                crowdAnimator.SetFloat(excitementParam, E);
            }

            // ── 깃발 흔들림 ───────────────────────────────────────
            if (flagRoots != null)
            {
                for (int i = 0; i < flagRoots.Length; i++)
                {
                    Transform f = flagRoots[i];
                    if (f == null) continue;
                    float ph = i * 1.37f;
                    float wave = Mathf.Sin(t * (2.4f + 2.6f * E) + ph) * (14f + 10f * E);
                    float tilt = Mathf.Sin(t * (4.1f + 3.0f * E) + ph * 1.7f) * (6f + 6f * E);
                    f.localRotation = Quaternion.Euler(tilt, wave, 0f);
                }
            }
        }

        /// <summary>저폴리 관중 한 명 메시(몸통 박스 + 머리 박스). 정점 수 ~32.</summary>
        public static Mesh BuildPersonMesh()
        {
            List<Vector3> verts = new List<Vector3>(64);
            List<int> tris = new List<int>(120);
            AddBox(verts, tris, new Vector3(0f, 0.42f, 0f), new Vector3(0.46f, 0.62f, 0.30f));
            AddBox(verts, tris, new Vector3(0f, 0.90f, 0f), new Vector3(0.30f, 0.30f, 0.30f));
            // 어깨/팔 (약간 벌린 실루엣)
            AddBox(verts, tris, new Vector3(-0.30f, 0.62f, 0f), new Vector3(0.12f, 0.42f, 0.14f));
            AddBox(verts, tris, new Vector3(0.30f, 0.62f, 0f), new Vector3(0.12f, 0.42f, 0.14f));

            Mesh m = new Mesh();
            m.name = "HeyLoserCrowdPerson";
            m.SetVertices(verts);
            m.SetTriangles(tris, 0);
            m.RecalculateNormals();
            m.RecalculateBounds();
            return m;
        }

        private static void AddBox(List<Vector3> verts, List<int> tris, Vector3 center, Vector3 size)
        {
            Vector3 h = size * 0.5f;
            int b = verts.Count;
            // 8 corners
            verts.Add(center + new Vector3(-h.x, -h.y, -h.z));
            verts.Add(center + new Vector3(h.x, -h.y, -h.z));
            verts.Add(center + new Vector3(h.x, h.y, -h.z));
            verts.Add(center + new Vector3(-h.x, h.y, -h.z));
            verts.Add(center + new Vector3(-h.x, -h.y, h.z));
            verts.Add(center + new Vector3(h.x, -h.y, h.z));
            verts.Add(center + new Vector3(h.x, h.y, h.z));
            verts.Add(center + new Vector3(-h.x, h.y, h.z));
            // 6 faces (front -Z, back +Z, left, right, top, bottom) — UnityEngine 면 방향(시계방향 = 앞면)
            AddQuad(tris, b + 0, b + 1, b + 2, b + 3); // -Z
            AddQuad(tris, b + 5, b + 4, b + 7, b + 6); // +Z
            AddQuad(tris, b + 4, b + 0, b + 3, b + 7); // -X
            AddQuad(tris, b + 1, b + 5, b + 6, b + 2); // +X
            AddQuad(tris, b + 3, b + 2, b + 6, b + 7); // +Y
            AddQuad(tris, b + 4, b + 5, b + 1, b + 0); // -Y
        }

        private static void AddQuad(List<int> tris, int a, int b, int c, int d)
        {
            tris.Add(a); tris.Add(b); tris.Add(c);
            tris.Add(a); tris.Add(c); tris.Add(d);
        }
    }
}
