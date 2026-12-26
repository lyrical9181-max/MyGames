using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

namespace HeyLoser
{
    /// <summary>
    /// 원클릭 자동 3D 경기장 생성기 — "진짜 도쿄 경마장 / 재팬월드컵" 느낌.
    ///
    ///  · 푸른 낮 하늘 + 뭉게구름 + 잔디(잔디결 줄무늬) 트랙 8레인 + 양옆 흙 트랙
    ///  · 바깥 흰색 가드레일(기둥·3단 가로대) + 거리 마커 100m…900m
    ///  · 8칸 출발 게이트 + 번호판(1~8) + 출발 배너 "제1회 헤이루저 월드컵"
    ///  · 빨강/하양 결승 폴대 + 체크무늬 결승선 + "FINISH" 결승 아치
    ///  · 3단 이상 대형 관중석(양쪽) + 움직이는 관중 1,600여 명(CrowdStandsController 인스턴싱)
    ///    + 카메라 플래시 + 응원 깃발/배너 + 대형 전광판(LIVE / 경주명 / 1위 / 남은 거리)
    ///  · 조명(태양 + 투광등 + 결승선 스포트라이트)
    ///
    /// ※ 나중에 고퀄 무료 3D 에셋(관중/스타디움/잔디)으로 교체하는 방법은 UNITY_SETUP_GUIDE.md 참고.
    /// </summary>
    [DisallowMultipleComponent]
    public class RaceTrackBuilder : MonoBehaviour
    {
        [Header("트랙 규격")]
        public float trackLength = 1000f;
        public int laneCount = 8;
        public float laneWidth = 5f;
        public int standSeed = 20261226;

        [Header("환경 색")]
        public Color skyColor = new Color(0.36f, 0.63f, 0.95f, 1f);
        public Color sunColor = new Color(1f, 0.96f, 0.88f, 1f);

        [Header("연결 (에디터 셋업 또는 런타임 자동 생성)")]
        public Transform cameraTransform;
        public CrowdStandsController crowd;
        public TextMesh scoreboardLiveText;
        public TextMesh scoreboardTitleText;
        public TextMesh scoreboardLeaderText;
        public TextMesh scoreboardDistanceText;
        public Transform startAnchor;
        public Transform finishAnchor;
        public Transform scoreboardAnchor;
        public Light sunLight;
        public bool built;

        // ── 트랙 좌표 ────────────────────────────────────────────
        public float HalfFieldWidth { get { return laneCount * laneWidth * 0.5f; } }   // 20m
        public float TurfHalfWidth { get { return HalfFieldWidth + 2f; } }              // 22m
        public float DirtHalfWidth { get { return TurfHalfWidth + 5f; } }               // 27m
        public float RailX { get { return DirtHalfWidth + 1.5f; } }                     // 28.5m
        public float LaneX(int laneIndex) { return (laneIndex - (laneCount - 1) * 0.5f) * laneWidth; }

        private readonly Dictionary<string, Material> _mats = new Dictionary<string, Material>();
        private Shader _litShader;
        private Shader _unlitShader;
        private float _zMid;
        private float _zSpan;
        private Transform _fenceRoot, _finishRoot, _gateRoot, _standRoot, _decorRoot, _bannerRoot;
        private List<Transform> _flagPivots = new List<Transform>();
        private Color[] _bannerColors;

        private void Awake()
        {
            BuildIfNeeded();
        }

        public void BuildIfNeeded()
        {
            if (built) return;
            BuildStadium();
        }

        // ─────────────────────────────────────────────────────────
        //  머티리얼 헬퍼
        // ─────────────────────────────────────────────────────────
        private Shader LitShader
        {
            get
            {
                if (_litShader == null)
                {
                    _litShader = Shader.Find("Standard");
                    if (_litShader == null) _litShader = Shader.Find("Legacy Shaders/Diffuse");
                    if (_litShader == null) _litShader = Shader.Find("Sprites/Default");
                }
                return _litShader;
            }
        }

        private Shader UnlitShader
        {
            get
            {
                if (_unlitShader == null)
                {
                    _unlitShader = Shader.Find("Sprites/Default");
                    if (_unlitShader == null) _unlitShader = LitShader;
                }
                return _unlitShader;
            }
        }

        public Material Lit(Color c, float smoothness = 0.08f, float metallic = 0f)
        {
            string key = "L_" + ColorUtility.ToHtmlStringRGBA(c) + "_" + smoothness.ToString("0.00") + "_" + metallic.ToString("0.00");
            Material m;
            if (_mats.TryGetValue(key, out m) && m != null) return m;
            m = new Material(LitShader);
            m.name = "HL_" + key;
            m.color = c;
            if (m.HasProperty("_Glossiness")) m.SetFloat("_Glossiness", smoothness);
            if (m.HasProperty("_Metallic")) m.SetFloat("_Metallic", metallic);
            m.enableInstancing = true;
            _mats[key] = m;
            return m;
        }

        public Material Unlit(Color c)
        {
            string key = "U_" + ColorUtility.ToHtmlStringRGBA(c);
            Material m;
            if (_mats.TryGetValue(key, out m) && m != null) return m;
            m = new Material(UnlitShader);
            m.name = "HL_" + key;
            m.color = c;
            _mats[key] = m;
            return m;
        }

        // ─────────────────────────────────────────────────────────
        //  프리미티브 헬퍼
        // ─────────────────────────────────────────────────────────
        private GameObject Prim(PrimitiveType type, string name, Transform parent, Vector3 localPos, Vector3 localScale, Material mat, Quaternion? localRot = null, bool keepShadowOff = true)
        {
            GameObject go = GameObject.CreatePrimitive(type);
            go.name = name;
            CrowdStandsController.DestroyCollider(go);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = localPos;
            go.transform.localRotation = localRot ?? Quaternion.identity;
            go.transform.localScale = localScale;
            MeshRenderer mr = go.GetComponent<MeshRenderer>();
            if (mr != null)
            {
                mr.sharedMaterial = mat;
                mr.shadowCastingMode = keepShadowOff ? ShadowCastingMode.Off : ShadowCastingMode.On;
                mr.receiveShadows = false;
            }
            return go;
        }

        private GameObject Cube(string name, Transform parent, Vector3 pos, Vector3 size, Material mat, Quaternion? rot = null)
        {
            return Prim(PrimitiveType.Cube, name, parent, pos, size, mat, rot);
        }

        private GameObject Cyl(string name, Transform parent, Vector3 pos, float radius, float height, Material mat, Quaternion? rot = null)
        {
            return Prim(PrimitiveType.Cylinder, name, parent, pos, new Vector3(radius * 2f, height * 0.5f, radius * 2f), mat, rot);
        }

        private GameObject Ball(string name, Transform parent, Vector3 pos, Vector3 size, Material mat)
        {
            return Prim(PrimitiveType.Sphere, name, parent, pos, size, mat);
        }

        private TextMesh Text(string name, Transform parent, Vector3 worldPos, Quaternion worldRot, string text, Color color, float heightMeters, TextAnchor anchor = TextAnchor.MiddleCenter, TextAlignment alignment = TextAlignment.Center)
        {
            GameObject go = new GameObject(name);
            go.transform.SetParent(parent, false);
            go.transform.position = worldPos;
            go.transform.rotation = worldRot;
            TextMesh tm = go.AddComponent<TextMesh>();
            tm.font = UiFont.Get();
            tm.fontSize = 96;
            tm.characterSize = Mathf.Max(0.01f, heightMeters / 9.6f);
            tm.anchor = anchor;
            tm.alignment = alignment;
            tm.color = color;
            tm.fontStyle = FontStyle.Bold;
            tm.text = text;
            MeshRenderer mr = go.GetComponent<MeshRenderer>();
            if (mr != null)
            {
                if (tm.font != null) mr.sharedMaterial = tm.font.material;
                mr.shadowCastingMode = ShadowCastingMode.Off;
                mr.receiveShadows = false;
            }
            return tm;
        }

        private Transform Child(string name)
        {
            Transform t = transform.Find(name);
            if (t == null)
            {
                GameObject go = new GameObject(name);
                go.transform.SetParent(transform, false);
                t = go.transform;
            }
            return t;
        }

        // ─────────────────────────────────────────────────────────
        //  경기장 생성 본체
        // ─────────────────────────────────────────────────────────
        [ContextMenu("Build Stadium Now")]
        public void BuildStadium()
        {
            _zMid = trackLength * 0.5f;
            _zSpan = trackLength + 80f;      // -20 ~ 1080

            _mats.Clear();
            _flagPivots = new List<Transform>();

            // 기존 생성물 제거 (재실행 대비)
            for (int i = transform.childCount - 1; i >= 0; i--)
            {
                Transform c = transform.GetChild(i);
                DestroyImmediate(c.gameObject);   // 즉시 제거(에디터 미리보기·런타임 재생성 모두 안전)
            }

            _fenceRoot = Child("Fence");
            _finishRoot = Child("FinishArea");
            _gateRoot = Child("StartGate");
            _standRoot = Child("Stands");
            _decorRoot = Child("Decor");
            _bannerRoot = Child("Banners");

            // ── 무료 3D 스타디움/관중 에셋으로 교체할 때 (UNITY_SETUP_GUIDE.md 8장 참고) ──
            //    · 일부만 교체: 아래 줄 중 원하는 BuildXxx() 를 주석 처리
            //      예) 스타디움만 내 에셋으로 → BuildStands(); 와 BuildCrowd(); 를 주석 처리
            //    · 전부 내 에셋으로: 이 함수 맨 위에  built = true; return;  를 넣으면 코드 생성 경기장을 끈다
            BuildEnvironment();
            BuildGroundAndTrack();          // 잔디/흙 트랙 · 줄무늬 · 레인선
            BuildRailsAndMarkers();         // 흰 가드레일 + 100m~900m 마커
            BuildStartGate();               // 8칸 출발 게이트 + 번호판 + 출발 배너
            BuildFinishArea();              // 체크무늬 결승선 + 빨강/하양 폴대 + FINISH 아치
            BuildStands();                  // ★ 관중석(양쪽 5단·3단) — 무료 스타디움 에셋으로 교체 시 주석
            BuildCrowd();                   // ★ 움직이는 관중 ~1,700명 — 무료 관중 에셋으로 교체 시 주석
            BuildBannersAndFlags();         // 현수막 + 응원 깃발
            BuildScoreboard();              // LIVE 전광판
            BuildFloodlightsAndLights();    // 태양 + 투광등 + 스포트라이트
            BuildClouds();                  // 뭉게구름

            // 앵커
            GameObject sa = new GameObject("StartAnchor");
            sa.transform.SetParent(transform, false);
            sa.transform.localPosition = new Vector3(0f, 0f, 0f);
            startAnchor = sa.transform;

            GameObject fa = new GameObject("FinishAnchor");
            fa.transform.SetParent(transform, false);
            fa.transform.localPosition = new Vector3(0f, 0f, trackLength);
            finishAnchor = fa.transform;

            built = true;
        }

        // ── 1) 하늘·안개·환경광 ──────────────────────────────────
        private void BuildEnvironment()
        {
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.64f, 0.76f, 0.92f);
            RenderSettings.ambientEquatorColor = new Color(0.56f, 0.62f, 0.56f);
            RenderSettings.ambientGroundColor = new Color(0.30f, 0.30f, 0.24f);
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogColor = new Color(0.72f, 0.84f, 0.97f);
            RenderSettings.fogDensity = 0.00028f;
            RenderSettings.skybox = null;
        }

        // ── 2) 잔디 바닥 · 잔디 트랙(줄무늬) · 흙 트랙 · 레인 구분선 ──
        private void BuildGroundAndTrack()
        {
            Material grass = Lit(new Color(0.20f, 0.50f, 0.16f), 0.02f);
            Material turfA = Lit(new Color(0.25f, 0.60f, 0.20f), 0.03f);
            Material turfB = Lit(new Color(0.20f, 0.53f, 0.17f), 0.03f);
            Material dirt = Lit(new Color(0.62f, 0.45f, 0.29f), 0.03f);
            Material laneLine = Lit(new Color(0.92f, 0.95f, 0.90f), 0.05f);

            Transform root = Child("Track");
            // 넓은 잔디밭
            Cube("Ground", root, new Vector3(0f, -0.5f, _zMid), new Vector3(520f, 1f, _zSpan + 500f), grass);

            // 잔디 트랙(잔디결 줄무늬)
            Cube("TurfBase", root, new Vector3(0f, 0.0f, _zMid), new Vector3(TurfHalfWidth * 2f, 0.06f, _zSpan), turfB);
            int stripes = Mathf.CeilToInt(_zSpan / 20f);
            for (int i = 0; i < stripes; i++)
            {
                float z = -20f + 10f + i * 20f;
                Cube("Stripe_" + i, root, new Vector3(0f, 0.035f, z), new Vector3(TurfHalfWidth * 2f, 0.02f, 10f), (i % 2 == 0) ? turfA : turfB);
            }

            // 양옆 흙 트랙
            float dirtW = DirtHalfWidth - TurfHalfWidth;                     // 5m
            float dirtX = (DirtHalfWidth + TurfHalfWidth) * 0.5f;            // 24.5m
            Cube("DirtLeft", root, new Vector3(-dirtX, 0.0f, _zMid), new Vector3(dirtW, 0.05f, _zSpan), dirt);
            Cube("DirtRight", root, new Vector3(dirtX, 0.0f, _zMid), new Vector3(dirtW, 0.05f, _zSpan), dirt);

            // 레인 구분선 (7개)
            for (int i = 0; i < laneCount - 1; i++)
            {
                float x = LaneX(i) + laneWidth * 0.5f;
                Cube("LaneLine_" + i, root, new Vector3(x, 0.06f, _zMid), new Vector3(0.10f, 0.015f, _zSpan - 10f), laneLine);
            }
            // 안쪽/바깥쪽 흰 경계선
            Cube("EdgeLineL", root, new Vector3(-TurfHalfWidth + 0.15f, 0.06f, _zMid), new Vector3(0.14f, 0.015f, _zSpan - 10f), laneLine);
            Cube("EdgeLineR", root, new Vector3(TurfHalfWidth - 0.15f, 0.06f, _zMid), new Vector3(0.14f, 0.015f, _zSpan - 10f), laneLine);
        }

        // ── 3) 흰색 가드레일 + 거리 마커 100m~900m ───────────────
        private void BuildRailsAndMarkers()
        {
            Material rail = Lit(new Color(0.95f, 0.95f, 0.95f), 0.25f);
            Material post = Lit(new Color(0.82f, 0.84f, 0.86f), 0.15f);
            Material signBg = Lit(new Color(0.08f, 0.12f, 0.26f), 0.1f);
            Material signWhite = Lit(new Color(0.97f, 0.97f, 0.95f), 0.1f);

            float railX = RailX;
            for (int s = -1; s <= 1; s += 2)
            {
                float x = s * railX;
                // 3단 가로대
                Cube("RailLow", _fenceRoot, new Vector3(x, 0.50f, _zMid), new Vector3(0.10f, 0.12f, _zSpan), rail);
                Cube("RailMid", _fenceRoot, new Vector3(x, 0.92f, _zMid), new Vector3(0.10f, 0.12f, _zSpan), rail);
                Cube("RailTop", _fenceRoot, new Vector3(x, 1.34f, _zMid), new Vector3(0.12f, 0.14f, _zSpan), rail);
                // 기둥 (10m 간격)
                int posts = Mathf.CeilToInt(_zSpan / 10f) + 1;
                for (int i = 0; i < posts; i++)
                {
                    float z = -20f + i * 10f;
                    Cube("Post", _fenceRoot, new Vector3(x, 0.75f, z), new Vector3(0.14f, 1.5f, 0.14f), post);
                }
            }

            // 거리 마커 (100m ~ 900m) — 양쪽 레일 바깥에 세워 두고, 안쪽(카메라 쪽)을 향해 글씨
            for (int d = 100; d <= 900; d += 100)
            {
                for (int s = -1; s <= 1; s += 2)
                {
                    float x = s * (railX + 1.1f);
                    Cube("MarkerPost_" + d, _fenceRoot, new Vector3(x, 1.0f, d), new Vector3(0.12f, 2.0f, 0.12f), post);
                    Cube("MarkerBoard_" + d, _fenceRoot, new Vector3(x, 2.55f, d), new Vector3(0.14f, 1.05f, 2.5f), signBg);
                    Cube("MarkerStripe_" + d, _fenceRoot, new Vector3(x, 3.12f, d), new Vector3(0.16f, 0.12f, 2.5f), signWhite);
                    // 화면에서 읽히도록: +X 쪽 마커는 -X(카메라 쪽)을 향해, -X 쪽 마커는 +X 를 향해
                    Quaternion rot = Quaternion.Euler(0f, s > 0 ? 90f : -90f, 0f);
                    Text("MarkerText_" + d, _fenceRoot, new Vector3(x - s * 0.10f, 2.52f, d), rot, d + "m", Color.white, 0.62f);
                }
            }
        }

        // ── 4) 출발 게이트 8칸 + 번호판 + 출발 배너 ──────────────
        private void BuildStartGate()
        {
            Material frame = Lit(new Color(0.93f, 0.93f, 0.95f), 0.3f);
            Material frameRed = Lit(new Color(0.86f, 0.16f, 0.14f), 0.3f);
            Material plate = Lit(new Color(0.07f, 0.10f, 0.22f), 0.15f);
            Color[] numColors = { new Color(1f, 0.86f, 0.3f), new Color(1f, 0.45f, 0.4f), new Color(1f, 0.86f, 0.3f), new Color(0.55f, 0.72f, 1f), new Color(0.5f, 0.92f, 0.82f), new Color(1f, 0.62f, 0.25f), new Color(0.45f, 0.9f, 0.86f), new Color(0.65f, 0.82f, 1f) };

            for (int i = 0; i < laneCount; i++)
            {
                float x = LaneX(i);
                float half = laneWidth * 0.5f - 0.35f;
                // 좌우 기둥 + 윗바 (출발 칸)
                Cube("GatePostL_" + i, _gateRoot, new Vector3(x - half, 1.6f, -1.2f), new Vector3(0.16f, 3.2f, 0.16f), frame);
                Cube("GatePostR_" + i, _gateRoot, new Vector3(x + half, 1.6f, -1.2f), new Vector3(0.16f, 3.2f, 0.16f), frame);
                Cube("GateTop_" + i, _gateRoot, new Vector3(x, 3.25f, -1.2f), new Vector3(half * 2f + 0.16f, 0.14f, 0.16f), i % 2 == 0 ? frame : frameRed);
                // 번호판 (1~8) — 출발선 뒤에서 번호가 보이게
                Cube("GatePlate_" + i, _gateRoot, new Vector3(x, 4.35f, -1.2f), new Vector3(1.5f, 1.1f, 0.12f), plate);
                Cube("GatePlateEdge_" + i, _gateRoot, new Vector3(x, 4.95f, -1.2f), new Vector3(1.6f, 0.1f, 0.14f), frame);
                Text("GateNumber_" + i, _gateRoot, new Vector3(x, 4.35f, -1.28f), Quaternion.identity, (i + 1).ToString(), numColors[i % numColors.Length], 0.72f);
            }

            // 출발선 (흰 줄)
            Material line = Lit(new Color(0.97f, 0.97f, 0.97f), 0.2f);
            Cube("StartLine", _gateRoot, new Vector3(0f, 0.07f, 0f), new Vector3(TurfHalfWidth * 2f, 0.02f, 0.5f), line);

            // 출발 배너 "제1회 헤이루저 월드컵"
            Material banner = Lit(new Color(0.06f, 0.09f, 0.24f), 0.15f);
            Cube("StartBanner", _gateRoot, new Vector3(0f, 7.4f, -1.2f), new Vector3(42f, 2.7f, 0.35f), banner);
            Cube("StartBannerTrim", _gateRoot, new Vector3(0f, 8.85f, -1.2f), new Vector3(42.4f, 0.22f, 0.45f), frameRed);
            Cube("StartBannerTrim2", _gateRoot, new Vector3(0f, 5.95f, -1.2f), new Vector3(42.4f, 0.22f, 0.45f), frameRed);
            Text("StartBannerText", _gateRoot, new Vector3(0f, 7.4f, -1.42f), Quaternion.identity, "제1회 헤이루저 월드컵", new Color(1f, 0.95f, 0.7f), 1.55f);
            // 기둥
            Cube("BannerPostL", _gateRoot, new Vector3(-21f, 5.6f, -1.2f), new Vector3(0.3f, 11.2f, 0.3f), frame);
            Cube("BannerPostR", _gateRoot, new Vector3(21f, 5.6f, -1.2f), new Vector3(0.3f, 11.2f, 0.3f), frame);
        }

        // ── 5) 결승선: 체크무늬 + 빨강/하양 결승 폴대 + FINISH 아치 ──
        private void BuildFinishArea()
        {
            float zf = trackLength;
            Material black = Lit(new Color(0.05f, 0.05f, 0.07f), 0.2f);
            Material white = Lit(new Color(0.96f, 0.96f, 0.96f), 0.25f);
            Material red = Lit(new Color(0.86f, 0.13f, 0.12f), 0.3f);
            Material beam = Lit(new Color(0.07f, 0.11f, 0.28f), 0.2f);
            Material goldMat = Lit(new Color(1f, 0.80f, 0.25f), 0.5f, 0.3f);

            // 체크무늬 결승선 (폭 44m × 세로 4m, 16×2칸)
            float width = TurfHalfWidth * 2f;
            int cols = 16;
            float cell = width / cols;
            for (int cx = 0; cx < cols; cx++)
            {
                for (int rz = 0; rz < 2; rz++)
                {
                    bool dark = ((cx + rz) % 2) == 0;
                    Cube("Check", _finishRoot, new Vector3(-width * 0.5f + cell * (cx + 0.5f), 0.075f, zf - 1f + rz * 2f), new Vector3(cell, 0.02f, 2f), dark ? black : white);
                }
            }

            // 아치 기둥 (빨강/하양 교대 6단) — 좌우
            float pillarX = TurfHalfWidth + 2.2f;
            for (int s = -1; s <= 1; s += 2)
            {
                for (int k = 0; k < 6; k++)
                {
                    Cyl("ArchPillar", _finishRoot, new Vector3(s * pillarX, 1.15f + k * 2.3f, zf), 0.55f, 2.3f, (k % 2 == 0) ? red : white);
                }
            }
            // 윗보 + 체크 무늬 띠 + FINISH 글씨
            Cube("ArchBeam", _finishRoot, new Vector3(0f, 14.1f, zf), new Vector3(pillarX * 2f + 2f, 1.6f, 1.3f), beam);
            for (int k = 0; k < 12; k++)
            {
                float x = -pillarX + 2.0f + k * ((pillarX * 2f - 4f) / 11f);
                Cube("ArchChecker", _finishRoot, new Vector3(x, 14.95f, zf), new Vector3((pillarX * 2f - 4f) / 11f, 0.35f, 1.4f), (k % 2 == 0) ? white : black);
            }
            Text("FinishText_L", _finishRoot, new Vector3(-0.72f, 14.05f, zf), Quaternion.Euler(0f, 90f, 0f), "FINISH", new Color(1f, 0.80f, 0.25f), 1.25f);
            Text("FinishText_R", _finishRoot, new Vector3(0.72f, 14.05f, zf), Quaternion.Euler(0f, -90f, 0f), "FINISH", new Color(1f, 0.80f, 0.25f), 1.25f);

            // 빨강/하양 결승 폴대 (레일 옆)
            for (int s = -1; s <= 1; s += 2)
            {
                for (int k = 0; k < 4; k++)
                {
                    Cyl("FinishPole", _finishRoot, new Vector3(s * (RailX + 0.9f), 0.9f + k * 1.8f, zf + 2.5f), 0.26f, 1.8f, (k % 2 == 0) ? red : white);
                }
                Ball("FinishPoleBall", _finishRoot, new Vector3(s * (RailX + 0.9f), 7.45f, zf + 2.5f), new Vector3(0.70f, 0.70f, 0.70f), goldMat);
            }
            // "HEY LOSER" 지면 문구 (결승선 앞)
            Text("FinishGroundText", _finishRoot, new Vector3(0f, 0.12f, zf - 12f), Quaternion.Euler(0f, 90f, 0f), "HEY  LOSER!", new Color(1f, 0.96f, 0.75f), 2.2f);
        }

        // ── 6) 대형 관중석 (양쪽 3단 이상) ────────────────────────
        private const float StandStartX = 32f;
        private const float TierDepth = 5.2f;
        private const float TierRise = 1.7f;
        private const float TierBaseY = 1.4f;
        private const int TierCountMain = 5;    // +X 쪽(메인, 카메라 반대편) 5단
        private const int TierCountSide = 3;    // -X 쪽(카메라 쪽) 3단

        private float TierTopY(int tier) { return TierBaseY + TierRise * tier; }
        private float TierSeatX(int side, int tier) { return side * (StandStartX + TierDepth * tier + TierDepth * 0.52f); }

        private void BuildStands()
        {
            Material concrete = Lit(new Color(0.72f, 0.74f, 0.78f), 0.05f);
            Material concreteDark = Lit(new Color(0.60f, 0.63f, 0.68f), 0.05f);
            Material wall = Lit(new Color(0.86f, 0.87f, 0.90f), 0.05f);
            Color[] fascia = {
                new Color(0.10f, 0.30f, 0.72f), new Color(0.96f, 0.96f, 0.96f), new Color(0.82f, 0.14f, 0.16f),
                new Color(0.96f, 0.96f, 0.96f), new Color(0.10f, 0.30f, 0.72f)
            };

            for (int side = -1; side <= 1; side += 2)
            {
                int tiers = side > 0 ? TierCountMain : TierCountSide;
                for (int k = 0; k < tiers; k++)
                {
                    float topY = TierTopY(k);
                    float x0 = side * (StandStartX + TierDepth * k);
                    float cx = x0 + side * TierDepth * 0.5f;
                    // 계단식 단
                    Cube("Tier_" + side + "_" + k, _standRoot, new Vector3(cx, topY * 0.5f, _zMid), new Vector3(TierDepth, topY, _zSpan), (k % 2 == 0) ? concrete : concreteDark);
                    // 앞면 파사드 컬러 띠 (관중석 앞면)
                    Material fm = Lit(fascia[k % fascia.Length], 0.1f);
                    Cube("TierFascia_" + side + "_" + k, _standRoot, new Vector3(x0 - side * 0.12f, topY - 0.45f, _zMid), new Vector3(0.22f, 0.9f, _zSpan), fm);
                }
                // 뒤쪽 벽
                float backX = side * (StandStartX + TierDepth * tiers + 0.3f);
                Cube("StandBackWall_" + side, _standRoot, new Vector3(backX, 9.5f, _zMid), new Vector3(0.6f, 19f, _zSpan), wall);
                // 앞쪽 난간 (관중석과 트랙 사이)
                Cube("StandFrontWall_" + side, _standRoot, new Vector3(side * (StandStartX - 0.6f), 0.9f, _zMid), new Vector3(0.5f, 1.8f, _zSpan), wall);
            }
        }

        private void BuildCrowd()
        {
            Transform existing = transform.Find("Crowd");
            GameObject cgo;
            if (existing != null) { cgo = existing.gameObject; crowd = cgo.GetComponent<CrowdStandsController>(); }
            else { cgo = new GameObject("Crowd"); cgo.transform.SetParent(transform, false); crowd = cgo.AddComponent<CrowdStandsController>(); }

            System.Random rng = new System.Random(standSeed);
            List<CrowdStandsController.Spawn> spawns = new List<CrowdStandsController.Spawn>(2000);
            float zStart = -18f, zEnd = trackLength + 55f;

            // +X 메인 관중석: 4개 단 전체를 빽빽하게(간격 2.7m)
            for (int tier = 0; tier < TierCountMain - 1; tier++)
            {
                float x = TierSeatX(1, tier);
                float y = TierTopY(tier);
                for (float z = zStart; z <= zEnd; z += 2.7f)
                {
                    if (rng.NextDouble() < 0.12) continue;
                    spawns.Add(MakeSpawn(rng, x + (float)(rng.NextDouble() - 0.5) * 1.6f, y, z + (float)(rng.NextDouble() - 0.5) * 1.2f, -90f, 8));
                }
            }
            // -X 관중석(카메라 쪽): 2개 단, 조금 성기게 (간격 4.4m)
            for (int tier = 0; tier < TierCountSide - 1; tier++)
            {
                float x = TierSeatX(-1, tier);
                float y = TierTopY(tier);
                for (float z = zStart; z <= zEnd; z += 4.4f)
                {
                    if (rng.NextDouble() < 0.30) continue;
                    spawns.Add(MakeSpawn(rng, x + (float)(rng.NextDouble() - 0.5) * 1.6f, y, z + (float)(rng.NextDouble() - 0.5) * 1.6f, 90f, 8));
                }
            }
            // 맨 꼭대기 단에도 듬성듬성
            for (int tier = TierCountMain - 1; tier < TierCountMain; tier++)
            {
                float x = TierSeatX(1, tier);
                float y = TierTopY(tier);
                for (float z = zStart; z <= zEnd; z += 5.0f)
                {
                    if (rng.NextDouble() < 0.30) continue;
                    spawns.Add(MakeSpawn(rng, x + (float)(rng.NextDouble() - 0.5) * 1.8f, y, z + (float)(rng.NextDouble() - 0.5) * 1.8f, -90f, 8));
                }
            }

            // 관중 색상 8종 (밝고 다채롭게 — 인스턴싱용 Standard 머티리얼)
            Color[] crowdColors =
            {
                new Color(0.95f, 0.27f, 0.25f), new Color(1.00f, 0.80f, 0.18f), new Color(0.20f, 0.50f, 0.95f),
                new Color(0.20f, 0.80f, 0.62f), new Color(0.95f, 0.45f, 0.75f), new Color(1.00f, 0.55f, 0.15f),
                new Color(0.95f, 0.95f, 0.95f), new Color(0.60f, 0.40f, 0.90f)
            };
            Material[] crowdMats = new Material[crowdColors.Length];
            for (int i = 0; i < crowdColors.Length; i++) crowdMats[i] = Lit(crowdColors[i], 0.05f);

            Material flashMat = Unlit(Color.white);
            Mesh personMesh = CrowdStandsController.BuildPersonMesh();
            Transform[] flags = _flagPivots.ToArray();
            crowd.Initialize(spawns.ToArray(), crowdMats, flashMat, personMesh, cameraTransform, flags);
        }

        private CrowdStandsController.Spawn MakeSpawn(System.Random rng, float x, float y, float z, float yaw, int colorCount)
        {
            CrowdStandsController.Spawn s = new CrowdStandsController.Spawn();
            s.pos = new Vector3(x, y, z);
            s.yaw = yaw;
            s.color = rng.Next(0, colorCount);
            s.energy = 0.78f + (float)rng.NextDouble() * 0.5f;
            s.scale = 1.22f + (float)rng.NextDouble() * 0.26f;
            return s;
        }

        // ── 7) 관중석 현수막 + 응원 깃발 ─────────────────────────
        private void BuildBannersAndFlags()
        {
            _bannerColors = new Color[]
            {
                new Color(0.86f, 0.35f, 0.17f), new Color(0.84f, 0.16f, 0.16f), new Color(0.96f, 0.71f, 0.00f), new Color(0.26f, 0.38f, 0.93f),
                new Color(0.16f, 0.62f, 0.56f), new Color(0.97f, 0.50f, 0.00f), new Color(0.31f, 0.80f, 0.77f), new Color(0.11f, 0.44f, 0.72f)
            };
            Material poleMat = Lit(new Color(0.78f, 0.80f, 0.84f), 0.3f, 0.2f);

            // 현수막: +X 메인 관중석 2번째 단 앞면에 70m 간격으로 레이서 컬러 배너
            int bi = 0;
            for (float z = 30f; z < trackLength; z += 70f)
            {
                Color c = _bannerColors[bi % _bannerColors.Length];
                bi++;
                float x = StandStartX + TierDepth * 1f - 0.35f;
                Cube("Banner", _bannerRoot, new Vector3(x, TierTopY(1) + 0.55f, z), new Vector3(0.14f, 1.15f, 10f), Lit(c, 0.1f));
                Cube("BannerStripe", _bannerRoot, new Vector3(x - 0.08f, TierTopY(1) + 0.55f, z), new Vector3(0.06f, 0.22f, 10f), Lit(new Color(0.97f, 0.97f, 0.97f), 0.1f));
            }

            // 깃발: +X 관중석 꼭대기 뒤 (45m 간격) + -X 쪽 (90m 간격)
            int fi = 0;
            float topMainY = TierTopY(TierCountMain - 1) + 0.2f;
            float topMainX = StandStartX + TierDepth * TierCountMain - 1.2f;
            for (float z = 18f; z <= trackLength + 40f; z += 45f)
            {
                AddFlag("FlagMain_" + fi, new Vector3(topMainX, topMainY, z), 5.2f, _bannerColors[fi % _bannerColors.Length], poleMat);
                fi++;
            }
            float topSideY = TierTopY(TierCountSide - 1) + 0.2f;
            float topSideX = -(StandStartX + TierDepth * TierCountSide - 1.2f);
            for (float z = 40f; z <= trackLength + 20f; z += 90f)
            {
                AddFlag("FlagSide_" + fi, new Vector3(topSideX, topSideY, z), 4.6f, _bannerColors[(fi * 3 + 1) % _bannerColors.Length], poleMat);
                fi++;
            }
            // 관중석 뒤편 큰 응원 깃발 몇 개 (트랙 안쪽을 향해)
            for (int k = 0; k < 8; k++)
            {
                float z = 60f + k * 125f;
                AddFlag("FlagBack_" + k, new Vector3(-(StandStartX + TierDepth * TierCountSide) - 0.2f, 12.5f, z), 6.5f, _bannerColors[(k * 5) % _bannerColors.Length], poleMat);
            }
        }

        private void AddFlag(string name, Vector3 basePos, float poleHeight, Color color, Material poleMat)
        {
            Cyl(name + "_Pole", _bannerRoot, basePos + new Vector3(0f, poleHeight * 0.5f, 0f), 0.09f, poleHeight, poleMat);
            GameObject pivot = new GameObject(name + "_Pivot");
            pivot.transform.SetParent(_bannerRoot, false);
            pivot.transform.localPosition = basePos + new Vector3(0f, poleHeight - 0.15f, 0f);
            // 깃발 천: 피벗에서 뻗어나가는 얇은 판
            Cube(name + "_Cloth", pivot.transform, new Vector3(0f, -0.75f, 1.35f), new Vector3(0.06f, 1.35f, 2.6f), Lit(color, 0.08f));
            Cube(name + "_ClothStripe", pivot.transform, new Vector3(0f, -0.75f, 1.35f), new Vector3(0.08f, 0.3f, 2.6f), Lit(new Color(0.97f, 0.97f, 0.97f), 0.08f));
            _flagPivots.Add(pivot.transform);
        }

        // ── 8) 대형 전광판 (LIVE + 경주명 + 1위 + 남은 거리) ──────
        private void BuildScoreboard()
        {
            float sx = 64.5f, sy = 27.5f, sz = 930f;
            Material board = Lit(new Color(0.03f, 0.05f, 0.13f), 0.25f);
            Material frame = Lit(new Color(0.86f, 0.87f, 0.90f), 0.2f);
            Material leg = Lit(new Color(0.55f, 0.58f, 0.63f), 0.2f, 0.2f);
            Material red = Unlit(new Color(1f, 0.25f, 0.22f, 1f));

            Cube("ScoreboardBody", _decorRoot, new Vector3(sx, sy, sz), new Vector3(1.2f, 13.5f, 26f), board);
            Cube("ScoreboardFrameTop", _decorRoot, new Vector3(sx - 0.1f, sy + 7.0f, sz), new Vector3(1.5f, 0.5f, 27f), frame);
            Cube("ScoreboardFrameBottom", _decorRoot, new Vector3(sx - 0.1f, sy - 7.0f, sz), new Vector3(1.5f, 0.5f, 27f), frame);
            Cube("ScoreboardFrameL", _decorRoot, new Vector3(sx - 0.1f, sy, sz - 13.2f), new Vector3(1.5f, 14.5f, 0.5f), frame);
            Cube("ScoreboardFrameR", _decorRoot, new Vector3(sx - 0.1f, sy, sz + 13.2f), new Vector3(1.5f, 14.5f, 0.5f), frame);
            Cyl("ScoreboardLeg1", _decorRoot, new Vector3(sx - 0.6f, 10.5f, sz - 7f), 0.6f, 21f, leg);
            Cyl("ScoreboardLeg2", _decorRoot, new Vector3(sx - 0.6f, 10.5f, sz + 7f), 0.6f, 21f, leg);
            GameObject anchor = new GameObject("ScoreboardAnchor");
            anchor.transform.SetParent(transform, false);
            anchor.transform.localPosition = new Vector3(sx, sy, sz);
            scoreboardAnchor = anchor.transform;

            // 화면(카메라 쪽 -X 를 향해 읽히게 회전 Y=+90)
            Quaternion face = Quaternion.Euler(0f, 90f, 0f);
            float tx = sx - 0.66f;
            Text("SB_Live", _decorRoot, new Vector3(tx, sy + 5.2f, sz - 8.2f), face, "● LIVE", new Color(1f, 0.25f, 0.22f), 1.9f);
            Text("SB_Sub", _decorRoot, new Vector3(tx, sy + 5.2f, sz + 0.5f), face, "제1회 헤이루저 월드컵", new Color(1f, 0.96f, 0.80f), 1.35f);
            scoreboardLiveText = Text("SB_LiveLine", _decorRoot, new Vector3(tx, sy + 1.6f, sz), face, "제1회 헤이루저 월드컵", new Color(0.92f, 0.96f, 1f), 1.75f);
            scoreboardLeaderText = Text("SB_Leader", _decorRoot, new Vector3(tx, sy - 1.6f, sz), face, "1위 —", new Color(1f, 0.85f, 0.25f), 1.9f);
            scoreboardDistanceText = Text("SB_Distance", _decorRoot, new Vector3(tx, sy - 4.8f, sz), face, "남은 거리 1000m", new Color(1f, 1f, 1f), 1.45f);
            scoreboardTitleText = scoreboardLiveText;

            // 전광판 위 LIVE 점등 느낌의 붉은 바
            Cube("SB_LiveBar", _decorRoot, new Vector3(tx - 0.05f, sy + 6.5f, sz), new Vector3(0.1f, 0.25f, 22f), Lit(new Color(0.9f, 0.12f, 0.12f), 0.2f));
        }

        // ── 9) 투광등 + 결승선 스포트라이트 ───────────────────────
        private void BuildFloodlightsAndLights()
        {
            Material poleMat = Lit(new Color(0.58f, 0.61f, 0.66f), 0.25f, 0.25f);
            Material lampMat = Unlit(new Color(1f, 0.97f, 0.82f, 1f));

            // 태양 (방향광) — 씬에 이미 방향광(에디터 셋업의 "Sun")이 있으면 그걸 재사용한다
            Light existingSun = null;
            Light[] sceneLights = Object.FindObjectsByType<Light>(FindObjectsSortMode.None);
            for (int i = 0; i < sceneLights.Length; i++)
            {
                if (sceneLights[i] != null && sceneLights[i].type == LightType.Directional && sceneLights[i].gameObject != gameObject)
                {
                    existingSun = sceneLights[i];
                    break;
                }
            }
            if (existingSun != null)
            {
                sunLight = existingSun;
                sunLight.color = sunColor;
                sunLight.intensity = 1.15f;
                sunLight.shadows = LightShadows.None;
                sunLight.transform.rotation = Quaternion.Euler(52f, -28f, 0f);
            }
            else
            {
                GameObject sunGo = new GameObject("Sun");
                sunGo.transform.SetParent(_decorRoot, false);
                sunGo.transform.rotation = Quaternion.Euler(52f, -28f, 0f);
                sunLight = sunGo.AddComponent<Light>();
                sunLight.type = LightType.Directional;
                sunLight.color = sunColor;
                sunLight.intensity = 1.15f;
                sunLight.shadows = LightShadows.None;
            }

            // 투광등 타워 (양쪽 3개씩)
            for (int s = -1; s <= 1; s += 2)
            {
                for (int k = 0; k < 3; k++)
                {
                    float z = 140f + k * 360f;
                    float x = s * 66f;
                    Cyl("LightTower", _decorRoot, new Vector3(x, 17f, z), 0.45f, 34f, poleMat);
                    Cube("LightLamp", _decorRoot, new Vector3(x - s * 1.6f, 34.2f, z), new Vector3(5.5f, 2.4f, 0.5f), lampMat, Quaternion.Euler(0f, 0f, 0f));
                    Cube("LightLampArm", _decorRoot, new Vector3(x - s * 0.8f, 34.2f, z), new Vector3(2.0f, 0.3f, 0.3f), poleMat);
                }
            }

            // 결승선 스포트라이트 2기
            AddSpot("SpotFinishA", new Vector3(-56f, 33f, 1010f), new Vector3(0f, 0f, 985f), new Color(1f, 0.97f, 0.9f), 2.4f, 78f, 150f);
            AddSpot("SpotFinishB", new Vector3(56f, 33f, 1010f), new Vector3(0f, 0f, 985f), new Color(1f, 0.97f, 0.9f), 2.4f, 78f, 150f);
            AddSpot("SpotMid", new Vector3(-56f, 33f, 500f), new Vector3(0f, 0f, 520f), new Color(1f, 0.97f, 0.9f), 1.5f, 85f, 160f);
        }

        private void AddSpot(string name, Vector3 pos, Vector3 lookAt, Color color, float intensity, float angle, float range)
        {
            GameObject go = new GameObject(name);
            go.transform.SetParent(_decorRoot, false);
            go.transform.position = pos;
            go.transform.rotation = Quaternion.LookRotation(lookAt - pos, Vector3.up);
            Light l = go.AddComponent<Light>();
            l.type = LightType.Spot;
            l.color = color;
            l.intensity = intensity;
            l.spotAngle = angle;
            l.range = range;
            l.shadows = LightShadows.None;
        }

        // ── 10) 뭉게구름 ─────────────────────────────────────────
        private void BuildClouds()
        {
            Material cloud = Lit(new Color(0.98f, 0.99f, 1f), 0.0f);
            if (cloud.HasProperty("_Glossiness") == false)
            {
                cloud = Unlit(new Color(0.98f, 0.99f, 1f, 1f));
            }
            System.Random rng = new System.Random(standSeed + 99);
            for (int c = 0; c < 13; c++)
            {
                float cx = -300f + (float)rng.NextDouble() * 600f;
                float cy = 115f + (float)rng.NextDouble() * 60f;
                float cz = -200f + (float)rng.NextDouble() * 1500f;
                int puffs = 4 + rng.Next(0, 3);
                for (int p = 0; p < puffs; p++)
                {
                    float ox = (float)(rng.NextDouble() - 0.5) * 95f;
                    float oy = (float)(rng.NextDouble() - 0.5) * 16f;
                    float oz = (float)(rng.NextDouble() - 0.5) * 55f;
                    float w = 55f + (float)rng.NextDouble() * 55f;
                    float h = 16f + (float)rng.NextDouble() * 12f;
                    Ball("CloudPuff", _decorRoot, new Vector3(cx + ox, cy + oy, cz + oz), new Vector3(w, h, w * 0.72f), cloud);
                }
            }
        }

        // ── 전광판 갱신 (RaceGameManager 가 주기적으로 호출) ─────
        public void UpdateScoreboard(string leaderText, float remainingMeters, bool live)
        {
            if (scoreboardLeaderText != null) scoreboardLeaderText.text = leaderText;
            if (scoreboardDistanceText != null)
            {
                int m = Mathf.CeilToInt(Mathf.Max(0f, remainingMeters));
                scoreboardDistanceText.text = "남은 거리 " + m + "m";
            }
            if (scoreboardLiveText != null) scoreboardLiveText.text = "제1회 헤이루저 월드컵";
        }
    }
}
