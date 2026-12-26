using UnityEngine;
using UnityEngine.Rendering;

namespace HeyLoser
{
    /// <summary>
    /// 주자 1명의 3D 연출 — "생동감 있게 달리는" 절차 애니메이션.
    ///
    ///  · 속도 비례 질주 바운스(hop/gallop cycle) + 전진 피치 기울기(lean forward) + 좌우 스트라이드 흔들림
    ///  · 발밑 연속 흙먼지/잔디 파편 파티클 (필살기 폭주 시 3배 + 금빛/청록 잔상 트레일 + 고스트)
    ///  · 패널티 코믹 포즈: 다비 오줌(웅크림+부들부들+노란 웅덩이), 잠듦, 냠냠, 폼잡기, 뒤집힘, 제자리 점프, 산책, 코스이탈
    ///  · 나중에 진짜 3D 리깅 모델(.fbx/.glb, Animator)을 붙일 때:
    ///      1) 이 컴포넌트의 modelRoot 아래에 FBX 인스턴스를 넣고
    ///      2) animator 칸에 Animator(파라미터 float "Speed" 0~1, 트리거 "Ultimate", "Penalty")를 연결하면
    ///         아래 Update 의 Animator 훅이 자동으로 Speed 를 넣어 실제 달리기 애니메이션으로 이어집니다.
    ///      (useRiggedModel = true 로 두면 빌보드는 자동으로 숨겨집니다)
    /// </summary>
    [DisallowMultipleComponent]
    public class RacerVisualController : MonoBehaviour
    {
        [Header("연결")]
        public RaceEngine engine;
        public RaceTrackBuilder track;
        public Transform cameraTransform;
        public int racerIndex = 0;

        [Header("캐릭터 아트")]
        public Texture2D characterTexture;     // Art/Characters/{id}_cutout.png (투명 배경 누끼)
        public float visualHeight = 3.4f;      // 빌보드 키(m)

        [Header("3D 리깅 모델 훅 (선택)")]
        public Transform modelRoot;            // 나중에 FBX(.glb/.fbx) 리깅 모델을 넣는 슬롯
        public Animator animator;              // Animator 파라미터: float "Speed" (0~1), trigger "Ultimate" / "Penalty"
        public bool useRiggedModel = false;

        [Header("연출 파라미터")]
        public float baseStrideHz = 2.3f;
        public float hopAmplitude = 0.30f;
        public float maxLeanDegrees = 18f;
        public float laneSwayAmplitude = 0.45f;

        // ── 런타임 ──────────────────────────────────────────────
        public RacerData Data { get { return RacerCatalog.ByIndex(racerIndex); } }
        public RacerState State { get; private set; }
        public float CurrentSpeed { get; private set; }       // m/s (스무딩)
        public float SpeedRatio { get; private set; }         // 1.0 = 기준 페이스(40m/s)

        private Transform _billboard;
        private MeshRenderer _billboardRenderer;
        private Material _billboardMat;
        private Transform _ghost;
        private Material _ghostMat;
        private Transform _shadowBlob;
        private TrailRenderer _trail;
        private ParticleSystem _dust;
        private Transform _dustTf;
        private Transform _puddle;
        private Material _puddleMat;
        private Transform _pivot;         // 기울기/바운스를 적용하는 피벗 (빌보드/고스트/트레일의 부모)

        private float _lastPos;
        private bool _hasLast;
        private float _phase;
        private float _lean;
        private float _swayX;
        private float _appearTime;
        private RaceEvent _lastEventSeen;
        private float _eventStartClock;
        private bool _fxReady;
        private bool _wasUltimate;
        private float _ultFxHold;         // 폭주 종료 후 잔상/트레일이 남는 시간
        private float _appliedSpeed;
        private int _lastPenaltyHash;
        private int _dustIndex = -1;

        private static readonly int SpeedHash = Animator.StringToHash("Speed");
        private static readonly int UltimateHash = Animator.StringToHash("Ultimate");
        private static readonly int PenaltyHash = Animator.StringToHash("Penalty");

        private void Awake()
        {
            EnsureVisuals();
        }

        private void OnEnable()
        {
            _appearTime = Time.time;
            _hasLast = false;
            _lastPos = 0f;
            CurrentSpeed = 0f;
            SpeedRatio = 0f;
        }

        // ─────────────────────────────────────────────────────────
        //  절차 비주얼 생성 (빌보드 · 그림자 · 트레일 · 먼지 · 웅덩이)
        // ─────────────────────────────────────────────────────────
        public void EnsureVisuals()
        {
            if (_fxReady) return;

            RacerData data = Data;
            if (_pivot == null)
            {
                Transform existing = transform.Find("Pivot");
                if (existing != null) _pivot = existing;
                else
                {
                    GameObject pgo = new GameObject("Pivot");
                    pgo.transform.SetParent(transform, false);
                    _pivot = pgo.transform;
                }
            }

            // 1) 빌보드 (캐릭터 누끼 PNG)
            if (_billboard == null)
            {
                Transform existing = _pivot.Find("Billboard");
                GameObject bgo;
                if (existing != null) bgo = existing.gameObject;
                else
                {
                    bgo = GameObject.CreatePrimitive(PrimitiveType.Quad);
                    bgo.name = "Billboard";
                    CrowdStandsController.DestroyCollider(bgo);
                    bgo.transform.SetParent(_pivot, false);
                }
                _billboard = bgo.transform;
                _billboardRenderer = bgo.GetComponent<MeshRenderer>();
                if (_billboardMat == null)
                {
                    Shader sh = Shader.Find("Sprites/Default");
                    if (sh == null) sh = Shader.Find("Unlit/Transparent");
                    if (sh == null) sh = Shader.Find("Standard");
                    _billboardMat = new Material(sh);
                    _billboardMat.name = "RacerBillboard_" + data.id;
                }
                _billboardMat.mainTexture = characterTexture;
                _billboardMat.color = Color.white;
                if (_billboardRenderer != null)
                {
                    _billboardRenderer.sharedMaterial = _billboardMat;
                    _billboardRenderer.shadowCastingMode = ShadowCastingMode.Off;
                    _billboardRenderer.receiveShadows = false;
                }
            }
            float aspect = 1f;
            if (characterTexture != null && characterTexture.height > 0)
            {
                aspect = (float)characterTexture.width / (float)characterTexture.height;
            }
            _billboard.localPosition = new Vector3(0f, visualHeight * 0.5f, 0f);
            _billboard.localRotation = Quaternion.identity;
            _billboard.localScale = new Vector3(visualHeight * aspect, visualHeight, 1f);

            // 2) 고스트 잔상 (폭주 중 뒤에 남는 반투명 잔상)
            if (_ghost == null)
            {
                Transform existing = _pivot.Find("Ghost");
                GameObject ggo;
                if (existing != null) ggo = existing.gameObject;
                else
                {
                    ggo = GameObject.CreatePrimitive(PrimitiveType.Quad);
                    ggo.name = "Ghost";
                    CrowdStandsController.DestroyCollider(ggo);
                    ggo.transform.SetParent(_pivot, false);
                }
                _ghost = ggo.transform;
                MeshRenderer gr = ggo.GetComponent<MeshRenderer>();
                if (_ghostMat == null)
                {
                    Shader sh = Shader.Find("Sprites/Default");
                    if (sh == null) sh = Shader.Find("Standard");
                    _ghostMat = new Material(sh);
                    _ghostMat.name = "RacerGhost_" + data.id;
                }
                _ghostMat.mainTexture = characterTexture;
                Color ac = data != null ? data.accentColor : Color.yellow;
                _ghostMat.color = new Color(ac.r, ac.g, ac.b, 0.38f);
                if (gr != null) { gr.sharedMaterial = _ghostMat; gr.shadowCastingMode = ShadowCastingMode.Off; gr.receiveShadows = false; }
            }
            _ghost.localPosition = new Vector3(0f, visualHeight * 0.5f, -2.2f);
            _ghost.localScale = new Vector3(visualHeight * aspect, visualHeight, 1f);
            _ghost.gameObject.SetActive(false);

            // 3) 바닥 그림자 블롭
            if (_shadowBlob == null)
            {
                Transform existing = transform.Find("ShadowBlob");
                GameObject sgo;
                if (existing != null) sgo = existing.gameObject;
                else
                {
                    sgo = GameObject.CreatePrimitive(PrimitiveType.Quad);
                    sgo.name = "ShadowBlob";
                    CrowdStandsController.DestroyCollider(sgo);
                    sgo.transform.SetParent(transform, false);
                    ShiftRenderer shift = sgo.AddComponent<ShiftRenderer>();
                    shift.sortingOrder = 1;
                }
                _shadowBlob = sgo.transform;
                MeshRenderer sr = sgo.GetComponent<MeshRenderer>();
                Shader sh = Shader.Find("Sprites/Default");
                if (sh == null) sh = Shader.Find("Standard");
                Material sm = new Material(sh);
                sm.name = "RacerShadow";
                sm.color = new Color(0f, 0f, 0f, 0.34f);
                if (sr != null) { sr.sharedMaterial = sm; sr.shadowCastingMode = ShadowCastingMode.Off; sr.receiveShadows = false; }
            }
            _shadowBlob.localPosition = new Vector3(0f, 0.045f, 0f);
            _shadowBlob.localRotation = Quaternion.Euler(90f, 0f, 0f);
            _shadowBlob.localScale = new Vector3(2.6f, 1.5f, 1f);

            // 4) 스피드 트레일 (폭주 중에만 emitting)
            if (_trail == null)
            {
                Transform existing = _pivot.Find("SpeedTrail");
                GameObject tgo;
                if (existing != null) tgo = existing.gameObject;
                else
                {
                    tgo = new GameObject("SpeedTrail");
                    tgo.transform.SetParent(_pivot, false);
                }
                _trail = tgo.GetComponent<TrailRenderer>();
                if (_trail == null) _trail = tgo.AddComponent<TrailRenderer>();
            }
            Color accent = data != null ? data.accentColor : Color.yellow;
            _trail.time = 0.30f;
            _trail.startWidth = 1.9f;
            _trail.endWidth = 0.05f;
            _trail.minVertexDistance = 0.4f;
            _trail.startColor = new Color(accent.r, accent.g, accent.b, 0.78f);
            _trail.endColor = new Color(accent.r, accent.g, accent.b, 0f);
            _trail.emitting = false;
            _trail.shadowCastingMode = ShadowCastingMode.Off;
            _trail.receiveShadows = false;
            _trail.alignment = LineAlignment.View;
            if (_trail.sharedMaterial == null)
            {
                Shader sh = Shader.Find("Sprites/Default");
                if (sh == null) sh = Shader.Find("Standard");
                Material tm = new Material(sh);
                tm.name = "RacerTrail_" + (data != null ? data.id : "x");
                tm.color = Color.white;
                _trail.sharedMaterial = tm;
            }
            _trail.gameObject.transform.localPosition = new Vector3(0f, visualHeight * 0.55f, -0.4f);

            // 5) 흙먼지 / 잔디 파편 파티클 시스템
            if (_dust == null)
            {
                Transform existing = transform.Find("DustParticles");
                GameObject dgo;
                if (existing != null) dgo = existing.gameObject;
                else
                {
                    dgo = new GameObject("DustParticles");
                    dgo.transform.SetParent(transform, false);
                }
                _dustTf = dgo.transform;
                _dustTf.localPosition = new Vector3(0f, 0.12f, -0.7f);
                _dust = dgo.GetComponent<ParticleSystem>();
                if (_dust == null) _dust = dgo.AddComponent<ParticleSystem>();
                ConfigureDust(_dust);
                _dustIndex = racerIndex;
            }
            else if (_dustIndex != racerIndex)
            {
                ConfigureDust(_dust);
                _dustIndex = racerIndex;
            }

            // 6) 다비 오줌 웅덩이 (pee 패널티 전용)
            if (_puddle == null)
            {
                Transform existing = transform.Find("Puddle");
                GameObject pgo;
                if (existing != null) pgo = existing.gameObject;
                else
                {
                    pgo = GameObject.CreatePrimitive(PrimitiveType.Quad);
                    pgo.name = "Puddle";
                    CrowdStandsController.DestroyCollider(pgo);
                    pgo.transform.SetParent(transform, false);
                }
                _puddle = pgo.transform;
                MeshRenderer pr = pgo.GetComponent<MeshRenderer>();
                if (_puddleMat == null)
                {
                    Shader sh = Shader.Find("Sprites/Default");
                    if (sh == null) sh = Shader.Find("Standard");
                    _puddleMat = new Material(sh);
                    _puddleMat.name = "RacerPuddle";
                }
                _puddleMat.color = new Color(1f, 0.86f, 0.18f, 0.78f);
                if (pr != null) { pr.sharedMaterial = _puddleMat; pr.shadowCastingMode = ShadowCastingMode.Off; pr.receiveShadows = false; }
            }
            _puddle.localPosition = new Vector3(0.5f, 0.06f, 0.6f);
            _puddle.localRotation = Quaternion.Euler(90f, 0f, 0f);
            _puddle.localScale = new Vector3(0f, 0f, 1f);
            _puddle.gameObject.SetActive(false);

            _fxReady = true;
        }

        private void ConfigureDust(ParticleSystem ps)
        {
            RacerData data = Data;
            Color dustCol = data != null
                ? Color.Lerp(new Color(0.72f, 0.58f, 0.40f, 0.85f), data.accentColor, 0.25f)
                : new Color(0.72f, 0.58f, 0.40f, 0.85f);

            ParticleSystem.MainModule main = ps.main;
            main.loop = true;
            main.playOnAwake = true;
            main.duration = 1f;
            main.startLifetime = 0.55f;
            main.startSpeed = 2.4f;
            main.startSize = 0.42f;
            main.startColor = dustCol;
            main.gravityModifier = 0.18f;
            main.simulationSpace = ParticleSystemSimulationSpace.World;
            main.maxParticles = 500;
            main.startRotation = 0f;

            ParticleSystem.EmissionModule em = ps.emission;
            em.enabled = true;
            em.rateOverTime = 0f;

            ParticleSystem.ShapeModule sh = ps.shape;
            sh.enabled = true;
            sh.shapeType = ParticleSystemShapeType.Cone;
            sh.angle = 19f;
            sh.radius = 0.32f;
            sh.rotation = new Vector3(-14f, 180f, 0f);

            ParticleSystem.ColorOverLifetimeModule col = ps.colorOverLifetime;
            col.enabled = true;
            Gradient g = new Gradient();
            g.SetKeys(
                new GradientColorKey[] { new GradientColorKey(Color.white, 0f), new GradientColorKey(Color.white, 1f) },
                new GradientAlphaKey[] { new GradientAlphaKey(0.9f, 0f), new GradientAlphaKey(0.62f, 0.4f), new GradientAlphaKey(0f, 1f) });
            col.color = new ParticleSystem.MinMaxGradient(g);

            ParticleSystem.SizeOverLifetimeModule sz = ps.sizeOverLifetime;
            sz.enabled = true;
            sz.size = new ParticleSystem.MinMaxCurve(1f, new AnimationCurve(
                new Keyframe(0f, 0.55f), new Keyframe(0.35f, 1.3f), new Keyframe(1f, 0.12f)));

            ParticleSystemRenderer pr = ps.GetComponent<ParticleSystemRenderer>();
            if (pr != null)
            {
                pr.renderMode = ParticleSystemRenderMode.Billboard;
                if (pr.sharedMaterial == null)
                {
                    Shader shader = Shader.Find("Sprites/Default");
                    if (shader == null) shader = Shader.Find("Standard");
                    Material m = new Material(shader);
                    m.name = "RacerDust_" + (data != null ? data.id : "x");
                    pr.sharedMaterial = m;
                }
                pr.shadowCastingMode = ShadowCastingMode.Off;
                pr.receiveShadows = false;
            }
        }

        /// <summary>RaceGameManager 가 시작 시 호출</summary>
        public void Initialize(RaceEngine raceEngine, RaceTrackBuilder trackBuilder, Transform cam)
        {
            engine = raceEngine;
            track = trackBuilder;
            cameraTransform = cam;
            _fxReady = false;          // racerIndex/텍스처가 나중에 바뀌었을 수 있으므로 색·텍스처를 다시 입힌다
            EnsureVisuals();
            ResetVisual();
        }

        public void ResetVisual()
        {
            _hasLast = false;
            _lastPos = 0f;
            CurrentSpeed = 0f;
            SpeedRatio = 0f;
            _phase = 0f;
            _lean = 0f;
            _swayX = 0f;
            _ultFxHold = 0f;
            _wasUltimate = false;
            _lastEventSeen = null;
            State = RacerState.Idle;
            if (_trail != null) { _trail.emitting = false; _trail.Clear(); }
            if (_ghost != null) _ghost.gameObject.SetActive(false);
            if (_puddle != null) _puddle.gameObject.SetActive(false);
            if (_dust != null)
            {
                _dust.Clear();
                ParticleSystem.EmissionModule em = _dust.emission;
                em.rateOverTime = 0f;
            }
            transform.localPosition = new Vector3(LaneX, 0f, 0f);
            transform.localRotation = Quaternion.identity;
            if (_pivot != null) { _pivot.localPosition = Vector3.zero; _pivot.localRotation = Quaternion.identity; _pivot.localScale = Vector3.one; }
        }

        private float LaneX
        {
            get
            {
                if (track != null) return track.LaneX(racerIndex);
                return (racerIndex - (RacerCatalog.Count - 1) * 0.5f) * 5f;
            }
        }

        // ─────────────────────────────────────────────────────────
        //  매 프레임 연출
        // ─────────────────────────────────────────────────────────
        private void LateUpdate()
        {
            if (!_fxReady) EnsureVisuals();
            float dt = Time.deltaTime;
            float udt = Time.unscaledDeltaTime;
            float time = Time.time;
            RacerData data = Data;

            // 빌보드가 항상 카메라를 향하도록
            FaceCamera();

            if (engine == null || engine.Simulation == null)
            {
                ApplyIdleVisual(data, udt, time);
                return;
            }

            RaceSimulation sim = engine.Simulation;
            float raceT = engine.RaceTime;
            float pos = sim.PositionAt(racerIndex, raceT);
            bool paused = engine.IsPaused;

            // ── 속도 계산 ─────────────────────────────────────────
            if (!paused && _hasLast && dt > 1e-5f)
            {
                float inst = (pos - _lastPos) / dt;
                if (inst < 0f) inst = 0f;
                CurrentSpeed = Mathf.Lerp(CurrentSpeed, inst, 1f - Mathf.Exp(-10f * dt));
            }
            else if (!paused && !_hasLast)
            {
                CurrentSpeed = 0f;
            }
            _lastPos = pos;
            _hasLast = true;
            SpeedRatio = CurrentSpeed / 40f;

            // ── 상태 판정 ─────────────────────────────────────────
            bool finished = raceT >= sim.finishTimes[racerIndex];
            RaceEvent ev = sim.ActiveEventAt(racerIndex, raceT);
            RacerState newState = RacerState.Running;
            if (!engine.IsRunning && !engine.IsComplete && raceT <= 0.001f) newState = RacerState.Idle;
            if (finished) newState = RacerState.Finished;
            else if (ev != null) newState = ev.kind == RaceEventKind.Ultimate ? RacerState.Ultimate : RacerState.Penalty;

            // 새 이벤트가 바뀌면 Animator 트리거 훅
            if (ev != _lastEventSeen)
            {
                _lastEventSeen = ev;
                _eventStartClock = time;
                if (animator != null && ev != null)
                {
                    // ★ 리깅 모델 훅: Animator 에 "Ultimate" / "Penalty" 트리거가 있으면 발동
                    if (ev.kind == RaceEventKind.Ultimate) animator.SetTrigger(UltimateHash);
                    else animator.SetTrigger(PenaltyHash);
                }
            }
            State = newState;

            // ── 위치 (레인 앞뒤) ───────────────────────────────────
            float x = LaneX + Mathf.Sin(raceT * 1.25f + racerIndex * 1.7f) * laneSwayAmplitude;
            float z = pos;
            float y = 0f;

            // ── 기본 질주 사이클 ───────────────────────────────────
            float speedClamp = Mathf.Clamp(SpeedRatio, 0f, 2.2f);
            bool stepping = !paused && !finished && (engine.IsRunning || raceT > 0.001f);
            float strideHz = baseStrideHz * (0.55f + 0.75f * Mathf.Min(speedClamp, 1.6f));
            if (newState == RacerState.Ultimate)
            {
                strideHz *= 1.45f;
                speedClamp = Mathf.Clamp(SpeedRatio + 0.6f, 0f, 2.6f);
            }
            if (stepping) _phase += dt * strideHz * Mathf.PI * 2f;

            float hopAmp = (0.10f + hopAmplitude * Mathf.Min(speedClamp, 1.5f));
            float hop = Mathf.Abs(Mathf.Sin(_phase)) * hopAmp;
            float targetLean = -(stepping ? Mathf.Lerp(5f, maxLeanDegrees, Mathf.Clamp01(speedClamp / 1.4f)) : 0f);
            float roll = Mathf.Sin(_phase * 0.5f) * (2.5f + 3.5f * Mathf.Min(speedClamp, 1.5f));
            float yaw = Mathf.Sin(_phase * 0.5f + 0.9f) * (4f + 3f * Mathf.Min(speedClamp, 1.5f));
            float squash = 1f + 0.07f * Mathf.Sin(_phase * 2f + 0.6f);
            float scaleMul = 1f;

            // ── 필살기 폭주 이펙트 ────────────────────────────────
            bool isUlt = newState == RacerState.Ultimate;
            if (isUlt) _ultFxHold = 0.55f;     // 폭주가 끝나도 잠깐 잔상 유지
            else _ultFxHold = Mathf.Max(0f, _ultFxHold - udt);
            float ultFx = isUlt ? 1f : Mathf.Clamp01(_ultFxHold / 0.55f) * 0.6f;

            if (isUlt)
            {
                targetLean = Mathf.Min(targetLean - 9f, -maxLeanDegrees - 6f);
                hop += Mathf.Abs(Mathf.Sin(_phase * 1.5f)) * 0.22f;
                roll *= 1.5f;
                scaleMul = 1.06f;
            }
            _lean = Mathf.Lerp(_lean, targetLean, 1f - Mathf.Exp(-8f * udt));
            _swayX = Mathf.Lerp(_swayX, 0f, 1f - Mathf.Exp(-6f * udt));

            // ── 패널티 코믹 포즈 ─────────────────────────────────
            if (newState == RacerState.Penalty && ev != null)
            {
                float pt = time - _eventStartClock;
                string fx = ev.effect;
                if (fx == "pee")
                {
                    // 다비: 웅크리고 부들부들 + 노란 웅덩이가 조금씩 커진다
                    _pivot.localScale = new Vector3(1.06f, 0.80f, 1f);
                    _lean = 2f;
                    roll = Mathf.Sin(time * 42f) * 2.2f;
                    yaw = 0f;
                    hop = 0f;
                    _swayX = Mathf.Sin(time * 37f) * 0.05f;
                    scaleMul = 1f;
                    if (_puddle != null)
                    {
                        _puddle.gameObject.SetActive(true);
                        float grow = Mathf.Clamp01(pt / 1.2f);
                        _puddle.localScale = new Vector3(1.2f + 1.9f * grow, 0.8f + 1.1f * grow, 1f);
                    }
                }
                else if (fx == "zzz")
                {
                    _lean = -2f; roll = Mathf.Sin(time * 1.6f) * 9f; yaw = 0f; hop = 0f;
                    squash = 1f + 0.02f * Mathf.Sin(time * 2.2f);
                }
                else if (fx == "snack")
                {
                    _lean = -4f; roll = Mathf.Sin(time * 1.5f) * 3f; hop = 0f;
                    squash = 1f + 0.05f * Mathf.Sin(time * 16f);
                }
                else if (fx == "pose")
                {
                    _lean = 9f; roll = Mathf.Sin(time * 2.4f) * 4f; hop = Mathf.Abs(Mathf.Sin(time * 3f)) * 0.06f;
                    scaleMul = 1.07f; squash = 1.02f;
                }
                else if (fx == "flip")
                {
                    // 거북킹 뒤집힘: 180° 뒤집혀 다리 버둥
                    roll = 180f + Mathf.Sin(time * 12f) * 7f;
                    _lean = 0f; yaw = 0f; hop = 0f;
                    _swayX = Mathf.Sin(time * 10f) * 0.12f;
                }
                else if (fx == "jump")
                {
                    // 치즈팡 깜짝: 제자리 점프
                    hop = Mathf.Abs(Mathf.Sin(time * 8.5f)) * 0.85f;
                    _lean = 0f; roll = Mathf.Sin(time * 30f) * 2f; yaw = 0f;
                    squash = 1f + 0.06f * Mathf.Sin(time * 17f);
                }
                else if (fx == "stroll")
                {
                    _lean = -1f; roll = Mathf.Sin(time * 1.7f) * 4f; hop = Mathf.Abs(Mathf.Sin(_phase * 0.6f)) * 0.05f;
                }
                else if (fx == "offtrack")
                {
                    // 펭귄: 옆으로 슬라이딩 이탈했다가 돌아옴
                    _swayX = Mathf.Sin(Mathf.Clamp01(pt / Mathf.Max(0.3f, ev.duration)) * Mathf.PI) * 3.0f;
                    roll = 10f; yaw = 26f; _lean = 0f; hop = Mathf.Abs(Mathf.Sin(_phase * 0.8f)) * 0.08f;
                }
                _phase += dt * 2.0f;    // 패널티 중에는 느린 보조 위상
            }
            else
            {
                if (_puddle != null && _puddle.gameObject.activeSelf) _puddle.gameObject.SetActive(false);
                _pivot.localScale = Vector3.Lerp(_pivot.localScale, new Vector3(scaleMul * (2f - squash), scaleMul * squash, 1f), 1f - Mathf.Exp(-14f * udt));
            }

            // ── 완주 후 ──────────────────────────────────────────
            if (finished)
            {
                int rank = 1;
                for (int k = 0; k < sim.finishOrder.Length; k++) if (sim.finishOrder[k] == racerIndex) { rank = k + 1; break; }
                bool champion = rank == 1;
                bool loser = rank == sim.finishOrder.Length;
                _lean = 0f;
                if (champion) { hop = Mathf.Abs(Mathf.Sin(time * 5.5f)) * 0.55f; roll = Mathf.Sin(time * 5.5f) * 5f; }
                else if (loser) { _lean = 12f; hop = 0f; roll = 0f; _pivot.localScale = new Vector3(1.04f, 0.9f, 1f); }
                else { hop = Mathf.Abs(Mathf.Sin(time * 2.2f)) * 0.05f; roll = 0f; }
                _swayX = 0f;
            }
            else if (newState == RacerState.Idle)
            {
                // 출발 대기: 제자리 호흡 + 살짝 까딱
                hop = Mathf.Abs(Mathf.Sin(time * 2.2f + racerIndex)) * 0.04f;
                _lean = 0f; roll = Mathf.Sin(time * 1.4f + racerIndex) * 1.5f; yaw = 0f;
            }

            // ── 적용 ─────────────────────────────────────────────
            transform.localPosition = new Vector3(x + _swayX, 0f, z);
            _pivot.localPosition = new Vector3(0f, hop, 0f);
            _pivot.localRotation = Quaternion.Euler(_lean, yaw, roll);

            // ── 이펙트: 트레일 · 고스트 · 먼지 ────────────────────
            UpdateFx(data, ultFx, newState, paused, stepping, speedClamp);

            // ── Animator 훅 (3D 리깅 모델) ────────────────────────
            float animSpeed = Mathf.Clamp01(SpeedRatio / 1.6f);
            if (isUlt) animSpeed = 1f;
            if (Mathf.Abs(animSpeed - _appliedSpeed) > 0.01f || animator != null)
            {
                _appliedSpeed = animSpeed;
                if (animator != null)
                {
                    // ★ Animator 파라미터 이름 "Speed" (0 = 서 있음, 1 = 전력 질주)
                    animator.SetFloat(SpeedHash, animSpeed, 0.08f, udt);
                }
            }

            // ── 빌보드 <-> 리깅 모델 토글 ─────────────────────────
            bool showBillboard = !useRiggedModel;
            if (_billboard != null && _billboard.gameObject.activeSelf != showBillboard) _billboard.gameObject.SetActive(showBillboard);
            if (_ghost != null && !showBillboard && _ghost.gameObject.activeSelf) _ghost.gameObject.SetActive(false);
            if (modelRoot != null) modelRoot.gameObject.SetActive(useRiggedModel);
        }

        private void UpdateFx(RacerData data, float ultFx, RacerState state, bool paused, bool stepping, float speedClamp)
        {
            bool fxOn = ultFx > 0.02f;

            // 트레일
            if (_trail != null)
            {
                bool wantTrail = fxOn;
                if (_trail.emitting != wantTrail) _trail.emitting = wantTrail;
                if (!wantTrail && _trail.time > 0f) { /* 자연 소멸 */ }
            }
            // 고스트
            if (_ghost != null)
            {
                bool wantGhost = fxOn && useRiggedModel == false;
                if (_ghost.gameObject.activeSelf != wantGhost) _ghost.gameObject.SetActive(wantGhost);
                if (wantGhost)
                {
                    Color ac = data != null ? data.accentColor : Color.yellow;
                    float a = 0.14f + 0.30f * ultFx;
                    _ghostMat.color = new Color(ac.r, ac.g, ac.b, a);
                }
            }
            // 먼지/잔디 파편
            if (_dust != null)
            {
                ParticleSystem.EmissionModule em = _dust.emission;
                float rate;
                if (paused || !stepping)
                {
                    rate = (state == RacerState.Penalty && speedClamp < 0.2f) ? 4f : 0f;
                }
                else
                {
                    rate = Mathf.Lerp(6f, 34f, Mathf.Clamp01(speedClamp / 1.3f));
                    if (fxOn) rate *= 3f;      // ★ 필살기 폭주 시 파편 3배
                }
                em.rateOverTime = rate;

                ParticleSystem.MainModule main = _dust.main;
                Color baseCol = data != null
                    ? Color.Lerp(new Color(0.72f, 0.58f, 0.40f, 0.85f), data.accentColor, fxOn ? 0.6f : 0.22f)
                    : new Color(0.72f, 0.58f, 0.40f, 0.85f);
                main.startColor = baseCol;
                main.startSpeed = fxOn ? 4.2f : 2.4f;
                main.startSize = fxOn ? 0.6f : 0.42f;
            }
        }

        private void ApplyIdleVisual(RacerData data, float udt, float time)
        {
            if (_pivot == null) return;
            float hop = Mathf.Abs(Mathf.Sin(time * 2.0f + racerIndex)) * 0.04f;
            transform.localPosition = new Vector3(LaneX, 0f, 0f);
            _pivot.localPosition = new Vector3(0f, hop, 0f);
            _pivot.localRotation = Quaternion.Euler(0f, 0f, Mathf.Sin(time * 1.4f + racerIndex) * 1.5f);
            if (_trail != null) _trail.emitting = false;
            if (_ghost != null && _ghost.gameObject.activeSelf) _ghost.gameObject.SetActive(false);
        }

        private void FaceCamera()
        {
            Transform cam = cameraTransform;
            if (cam == null)
            {
                if (Camera.main != null) cam = Camera.main.transform;
                else return;
            }
            if (_billboard != null) _billboard.rotation = cam.rotation;
            if (_ghost != null && _ghost.gameObject.activeSelf) _ghost.rotation = cam.rotation;
        }

        /// <summary>미래의 3D 리깅 모델(.fbx/.glb) 연결 도우미 — 에디터 메뉴/코드에서 호출 가능</summary>
        public void AttachRiggedModel(Transform rigRoot, Animator rigAnimator)
        {
            modelRoot = rigRoot;
            animator = rigAnimator;
            useRiggedModel = rigRoot != null;
            if (modelRoot != null)
            {
                modelRoot.SetParent(_pivot != null ? _pivot : transform, false);
                modelRoot.localPosition = Vector3.zero;
                modelRoot.localRotation = Quaternion.identity;
            }
        }
    }

    /// <summary>그림자 블롭 등 반투명 쿼드를 불투명보다 나중에 그리기 위한 정렬 보조</summary>
    public class ShiftRenderer : MonoBehaviour
    {
        public int sortingOrder = 0;

        private void Start()
        {
            Renderer r = GetComponent<Renderer>();
            if (r != null)
            {
                r.sortingOrder = sortingOrder;
                r.shadowCastingMode = ShadowCastingMode.Off;
                r.receiveShadows = false;
            }
        }
    }
}
