using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;

namespace HeyLoser
{
    /// <summary>
    /// 헤이루저 전체 흐름 오케스트레이터.
    ///
    ///   인트로 카메라 → 카운트다운(3·2·1·GO!) → 출발(벨 + opening 해설 + 발굽/함성 루프)
    ///   → 필살기: [컷신 오버레이(3초) + 폭주 해설] → 시뮬레이션 재개 → 폭풍 가속(2~4명 추월) + 카메라 클로즈업
    ///   → 결승선 150m 전: 포토피니시 앵글 + 슬로모션 → 완주 → 결과 화면(HEY LOSER!) → 다시하기
    ///
    /// 이 컴포넌트 하나만 씬에 있으면(다른 참조가 비어 있어도) Awake 에서 카메라·경기장·주자·HUD·오디오 5채널·
    /// 컷신 오버레이를 전부 자동으로 만들어 준다. (에디터 메뉴 HeyLoser → Setup 3D Race Scene 이 미리 조립해 두기도 함)
    /// </summary>
    [DisallowMultipleComponent]
    public class RaceGameManager : MonoBehaviour
    {
        public enum Phase { Boot, Countdown, Racing, Cutscene, Result }

        [Header("캐릭터 아트 (8명 · 누끼 PNG, 에디터 셋업이 자동 연결)")]
        public Texture2D[] characterTextures;

        [Header("오디오 클립 (에디터 셋업이 자동 연결)")]
        public AudioClip[] commentaryClips;
        public AudioClip hoofLoopClip;
        public AudioClip crowdLoopClip;
        public AudioClip startBellClip;
        public AudioClip ultBoomClip;
        public AudioClip finishFanfareClip;

        [Header("셰이더 워밍업 머티리얼 (빌드에 Standard/Sprites 셰이더 포함용)")]
        public Material[] warmupMaterials;

        [Header("컷신 규칙")]
        public bool cutscenesEnabled = true;
        [Tooltip("같은 캐릭터의 컷신은 한 경기에 1번만")] public bool cutsceneOncePerRacer = true;
        [Tooltip("컷신 최소 간격(레이스 시간 초)")] public float cutsceneMinGap = 3.6f;
        public int maxCutscenesPerRace = 4;

        [Header("시작 흐름")]
        public bool autoStartOnPlay = true;
        public float countdownStepSeconds = 0.85f;
        public bool useFixedSeed = false;
        public int fixedSeed = 20261226;

        [Header("연결 (비어 있으면 Awake 에서 자동 생성)")]
        public RaceEngine engine;
        public BroadcastAudioManager audioManager;
        public RaceCameraController cameraController;
        public Camera mainCamera;
        public RaceTrackBuilder track;
        public HeyLoserHUD hud;
        public CutsceneOverlayController cutsceneOverlay;
        public RacerVisualController[] racers;
        public AudioListener audioListener;

        public Phase CurrentPhase { get; private set; }
        public RaceEngine Engine { get { return engine; } }
        public RacerVisualController[] Racers { get { return racers; } }

        // ── 내부 상태 ──────────────────────────────────────────
        private readonly HashSet<string> _playedCutscene = new HashSet<string>();
        private int _cutsceneCount;
        private float _lastCutsceneRaceTime = -99f;
        private bool _dabiPenVoicePlayed;
        private float _resultShownAt;
        private float _scoreboardTimer;
        private float _hudRefreshTimer;
        private Coroutine _introRoutine;
        private bool _initialized;
        private int[] _rankBuffer;

        // ─────────────────────────────────────────────────────────
        //  초기화
        // ─────────────────────────────────────────────────────────
        private void Awake()
        {
            EnsureAll();
        }

        private void Start()
        {
            if (autoStartOnPlay) RequestRestart();
        }

        /// <summary>필요한 오브젝트/컴포넌트/참조를 전부 보장한다 (에디터 셋업이 없어도 동작).</summary>
        public void EnsureAll()
        {
            if (_initialized) return;
            _initialized = true;

            // 1) 엔진
            if (engine == null) engine = GetComponent<RaceEngine>();
            if (engine == null) engine = gameObject.AddComponent<RaceEngine>();
            engine.useFixedSeed = useFixedSeed;
            engine.fixedSeed = fixedSeed;

            // 2) 오디오 5채널
            if (audioManager == null) audioManager = GetComponent<BroadcastAudioManager>();
            if (audioManager == null) audioManager = gameObject.AddComponent<BroadcastAudioManager>();
            if (commentaryClips != null && commentaryClips.Length > 0 && (audioManager.commentaryClips == null || audioManager.commentaryClips.Length == 0))
                audioManager.commentaryClips = commentaryClips;
            if (audioManager.hoofLoopClip == null) audioManager.hoofLoopClip = hoofLoopClip;
            if (audioManager.crowdLoopClip == null) audioManager.crowdLoopClip = crowdLoopClip;
            if (audioManager.startBellClip == null) audioManager.startBellClip = startBellClip;
            if (audioManager.ultBoomClip == null) audioManager.ultBoomClip = ultBoomClip;
            if (audioManager.finishFanfareClip == null) audioManager.finishFanfareClip = finishFanfareClip;
            audioManager.EnsureChannels();
            audioManager.RebuildClips();

            // 3) 카메라
            if (mainCamera == null && cameraController != null) mainCamera = cameraController.cam;
            if (mainCamera == null)
            {
                GameObject camGo = GameObject.Find("Main Camera");
                if (camGo != null) mainCamera = camGo.GetComponent<Camera>();
            }
            if (mainCamera == null)
            {
                Camera[] allCams = Object.FindObjectsByType<Camera>(FindObjectsSortMode.None);
                if (allCams != null && allCams.Length > 0) mainCamera = allCams[0];
            }
            if (mainCamera == null)
            {
                GameObject camGo = new GameObject("Main Camera");
                camGo.tag = "MainCamera";
                mainCamera = camGo.AddComponent<Camera>();
                camGo.AddComponent<AudioListener>();
            }
            if (cameraController == null) cameraController = mainCamera.GetComponent<RaceCameraController>();
            if (cameraController == null) cameraController = mainCamera.gameObject.AddComponent<RaceCameraController>();
            cameraController.cam = mainCamera;
            if (audioListener == null) audioListener = mainCamera.GetComponent<AudioListener>();
            if (audioListener == null) audioListener = mainCamera.gameObject.AddComponent<AudioListener>();

            // 4) 경기장
            if (track == null) track = FindFirst<RaceTrackBuilder>();
            if (track == null)
            {
                GameObject tgo = new GameObject("Track");
                tgo.transform.SetParent(transform, false);
                track = tgo.AddComponent<RaceTrackBuilder>();
            }
            track.cameraTransform = mainCamera.transform;
            track.BuildIfNeeded();
            if (track.crowd != null) track.crowd.cameraTransform = mainCamera.transform;

            // 5) 주자 8명
            if (racers == null || racers.Length != RacerCatalog.Count || racers[0] == null)
            {
                racers = new RacerVisualController[RacerCatalog.Count];
                Transform root = transform.Find("Racers");
                if (root == null)
                {
                    GameObject rgo = new GameObject("Racers");
                    rgo.transform.SetParent(transform, false);
                    root = rgo.transform;
                }
                for (int i = 0; i < RacerCatalog.Count; i++)
                {
                    RacerData data = RacerCatalog.ByIndex(i);
                    Transform existing = root.Find("Racer_" + (i + 1) + "_" + data.id);
                    RacerVisualController rc;
                    if (existing != null) rc = existing.GetComponent<RacerVisualController>();
                    else
                    {
                        GameObject go = new GameObject("Racer_" + (i + 1) + "_" + data.id);
                        go.transform.SetParent(root, false);
                        rc = go.AddComponent<RacerVisualController>();
                    }
                    rc.racerIndex = i;
                    racers[i] = rc;
                }
            }
            for (int i = 0; i < racers.Length; i++)
            {
                RacerVisualController rc = racers[i];
                if (rc == null) continue;
                rc.racerIndex = i;
                if (rc.characterTexture == null && characterTextures != null && i < characterTextures.Length) rc.characterTexture = characterTextures[i];
                rc.Initialize(engine, track, mainCamera.transform);
                rc.transform.localPosition = new Vector3(track.LaneX(i), 0f, 0f);
            }

            // 6) 카메라 연결
            cameraController.engine = engine;
            cameraController.track = track;
            cameraController.cam = mainCamera;
            Transform[] roots = new Transform[racers.Length];
            for (int i = 0; i < racers.Length; i++) roots[i] = racers[i] != null ? racers[i].transform : null;
            cameraController.racerRoots = roots;
            cameraController.ApplyCameraBasics();

            // 7) HUD
            if (hud == null) hud = FindFirst<HeyLoserHUD>();
            if (hud == null)
            {
                GameObject hgo = new GameObject("HUDCanvas", typeof(RectTransform));
                hgo.transform.SetParent(transform, false);
                Canvas c = hgo.AddComponent<Canvas>();
                c.renderMode = RenderMode.ScreenSpaceOverlay;
                c.sortingOrder = 100;
                CanvasScaler cs = hgo.AddComponent<CanvasScaler>();
                cs.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
                cs.referenceResolution = new Vector2(1920f, 1080f);
                cs.matchWidthOrHeight = 0.5f;
                hgo.AddComponent<GraphicRaycaster>();
                hud = hgo.AddComponent<HeyLoserHUD>();
            }
            hud.engine = engine;
            hud.track = track;
            hud.EnsureUi();
            hud.RestartRequested += RequestRestart;
            hud.MuteToggleRequested += ToggleMute;
            hud.SetMuted(audioManager.IsMuted);

            // 8) 컷신 오버레이
            if (cutsceneOverlay == null) cutsceneOverlay = FindFirst<CutsceneOverlayController>();
            if (cutsceneOverlay == null)
            {
                GameObject cgo = new GameObject("CutsceneOverlay");
                cgo.transform.SetParent(transform, false);
                cutsceneOverlay = cgo.AddComponent<CutsceneOverlayController>();
                cutsceneOverlay.cutsceneSource = audioManager.cutsceneSource;
            }
            cutsceneOverlay.cutsceneSource = audioManager.cutsceneSource;
            cutsceneOverlay.EnsureUi();
            cutsceneOverlay.EnsureVideo();

            // 9) 이벤트 시스템 (버튼 클릭용 — 없으면 생성)
            EnsureEventSystem();

            // 10) 엔진 콜백
            engine.OnUltimateTriggered -= HandleUltimate;
            engine.OnUltimateTriggered += HandleUltimate;
            engine.OnPenaltyTriggered -= HandlePenalty;
            engine.OnPenaltyTriggered += HandlePenalty;
            engine.OnRaceComplete -= HandleRaceComplete;
            engine.OnRaceComplete += HandleRaceComplete;
            engine.OnRacerFinished -= HandleRacerFinished;
            engine.OnRacerFinished += HandleRacerFinished;

            // 11) 셰이더 워밍업 참조 유지 (최적화로 제거되지 않게)
            if (warmupMaterials != null && warmupMaterials.Length > 0)
            {
                int dummy = 0;
                for (int i = 0; i < warmupMaterials.Length; i++) if (warmupMaterials[i] != null) dummy++;
            }
        }

        private T FindFirst<T>() where T : Object
        {
            return Object.FindFirstObjectByType<T>();
        }

        private void EnsureEventSystem()
        {
            if (UnityEngine.EventSystems.EventSystem.current != null) return;
            GameObject es = new GameObject("EventSystem");
            es.transform.SetParent(transform, false);
            es.AddComponent<UnityEngine.EventSystems.EventSystem>();
            es.AddComponent<UnityEngine.EventSystems.StandaloneInputModule>();
        }

        private void OnDestroy()
        {
            if (engine != null)
            {
                engine.OnUltimateTriggered -= HandleUltimate;
                engine.OnPenaltyTriggered -= HandlePenalty;
                engine.OnRaceComplete -= HandleRaceComplete;
                engine.OnRacerFinished -= HandleRacerFinished;
            }
            if (hud != null)
            {
                hud.RestartRequested -= RequestRestart;
                hud.MuteToggleRequested -= ToggleMute;
            }
        }

        // ─────────────────────────────────────────────────────────
        //  레이스 시작 / 재시작
        // ─────────────────────────────────────────────────────────
        public void RequestRestart()
        {
            if (!_initialized) EnsureAll();
            if (_introRoutine != null) StopCoroutine(_introRoutine);
            StartCoroutine(RestartRoutine());
        }

        private IEnumerator RestartRoutine()
        {
            // 기존 상태 정리
            if (cutsceneOverlay != null) cutsceneOverlay.HideImmediate();
            engine.StopRace();
            engine.SetPaused(false);
            audioManager.ResetForNewRace();
            hud.HideResult();
            hud.HideCountdown();
            for (int i = 0; i < racers.Length; i++) if (racers[i] != null) racers[i].ResetVisual();
            cameraController.ResetToIntro(true);
            cameraController.ApplyCameraBasics();

            _playedCutscene.Clear();
            _cutsceneCount = 0;
            _lastCutsceneRaceTime = -99f;
            _dabiPenVoicePlayed = false;
            yield return null;

            _phase = Phase.Countdown;
            for (int n = 3; n >= 1; n--)
            {
                hud.ShowCountdown(n.ToString(), n == 1 ? new Color(1f, 0.86f, 0.3f) : Color.white, countdownStepSeconds);
                yield return new WaitForSeconds(countdownStepSeconds);
            }
            hud.ShowCountdown("GO!", new Color(1f, 0.88f, 0.25f), 0.85f);
            BeginRaceNow();
            yield return new WaitForSeconds(0.5f);
            hud.HideCountdown();
        }

        private Phase _phase
        {
            get { return CurrentPhase; }
            set { CurrentPhase = value; }
        }

        private void BeginRaceNow()
        {
            int? seed = useFixedSeed ? (int?)fixedSeed : (int?)null;
            engine.BeginRace(seed);
            engine.playbackSpeed = 1f;
            audioManager.PlayStartBell();
            audioManager.PlayOpening();
            audioManager.StartLoops();
            cameraController.OnRaceStarted();
            _phase = Phase.Racing;
        }

        // ─────────────────────────────────────────────────────────
        //  엔진 콜백
        // ─────────────────────────────────────────────────────────
        private Texture FallbackTexture(RacerData racer)
        {
            if (characterTextures == null || racer == null) return null;
            int idx = RacerCatalog.IndexOf(racer.id);
            if (idx < 0 || idx >= characterTextures.Length) return null;
            return characterTextures[idx];
        }

        private void HandleUltimate(RacerData racer, RaceEvent ev)
        {
            hud.ShowUltimateBanner(racer, ev);
            cameraController.FocusUltimate(ev.racerIndex, ev.duration);

            float raceT = engine.RaceTime;
            bool gapOk = (raceT - _lastCutsceneRaceTime) >= cutsceneMinGap;
            bool onceOk = !cutsceneOncePerRacer || !_playedCutscene.Contains(racer.id);
            bool canCutscene = cutscenesEnabled && cutsceneOverlay != null && gapOk && onceOk && _cutsceneCount < maxCutscenesPerRace;

            if (canCutscene)
            {
                _phase = Phase.Cutscene;
                _playedCutscene.Add(racer.id);
                _cutsceneCount++;
                _lastCutsceneRaceTime = raceT;

                // ★ 컷신 동안 레이스 시뮬레이션만 멈춘다. 해설은 채널 1에서 계속 흐른다.
                engine.SetPaused(true);
                audioManager.OnCutsceneStarted();
                audioManager.PlayCommentary(racer.commentaryKey);
                audioManager.PlayUltBoom();
                cameraController.Shake(0.18f, 0.4f);

                cutsceneOverlay.Play(racer.cutsceneKey, racer.skillName,
                    racer.number + "번 " + racer.displayName,
                    FallbackTexture(racer), racer.accentColor, HandleCutsceneDone);
            }
            else
            {
                audioManager.PlayUltBoom();
                cameraController.Shake(0.12f, 0.32f);
            }
        }

        private void HandleCutsceneDone()
        {
            audioManager.OnCutsceneEnded();
            if (_phase == Phase.Cutscene)
            {
                _phase = Phase.Racing;
                engine.SetPaused(false);
            }
        }

        private void HandlePenalty(RacerData racer, RaceEvent ev)
        {
            hud.ShowPenaltyBanner(racer, ev);
            cameraController.Shake(0.05f, 0.2f);
            if (racer != null && racer.id == "dabi" && !_dabiPenVoicePlayed && !string.IsNullOrEmpty(racer.penaltyVoiceKey))
            {
                _dabiPenVoicePlayed = true;
                audioManager.PlayPenaltyCommentary(racer);
            }
        }

        private void HandleRacerFinished(RacerData racer, int rank)
        {
            if (rank == 1)
            {
                cameraController.Shake(0.08f, 0.3f);
            }
        }

        private void HandleRaceComplete(RacerData[] finalOrder)
        {
            _phase = Phase.Result;
            _resultShownAt = Time.unscaledTime;
            engine.playbackSpeed = 1f;
            audioManager.StopLoops();
            audioManager.PlayFinishFanfare();
            audioManager.PlayFinishLoser();
            hud.ShowResult(engine.Simulation);
            cameraController.OnRaceComplete();
        }

        public void ToggleMute()
        {
            bool muted = audioManager.ToggleMute();
            hud.SetMuted(muted);
        }

        // ─────────────────────────────────────────────────────────
        //  매 프레임: 슬로모션 · 사운드 믹스 · 전광판 · 단축키
        // ─────────────────────────────────────────────────────────
        private void Update()
        {
            if (!_initialized) return;
            float udt = Time.unscaledDeltaTime;

            // 단축키
            if (Input.GetKeyDown(KeyCode.M)) ToggleMute();
            if (Input.GetKeyDown(KeyCode.R)) { RequestRestart(); return; }
            if (_phase == Phase.Result && Time.unscaledTime - _resultShownAt > 0.8f
                && (Input.GetKeyDown(KeyCode.Space) || Input.GetKeyDown(KeyCode.Return)))
            {
                RequestRestart();
                return;
            }

            if (engine.Simulation == null) return;
            RaceSimulation sim = engine.Simulation;
            float t = engine.RaceTime;

            // 슬로모션(포토피니시)은 카메라가 요청한 배속을 엔진에 반영 — 컷신 정지 중에는 건드리지 않는다
            if (_phase == Phase.Racing)
            {
                engine.playbackSpeed = cameraController.RequestedTimeScale;
            }

            // 선두/그룹 정보
            if (_rankBuffer == null) _rankBuffer = new int[RacerCatalog.Count];
            int rankCount = engine.FillRankOrder(_rankBuffer);
            int leader = rankCount > 0 ? _rankBuffer[0] : 0;
            float leaderPos = sim.PositionAt(leader, t);
            float progress = Mathf.Clamp01(leaderPos / RaceSimulation.TrackLength);
            float tension = Mathf.Clamp01((progress - 0.50f) / 0.45f);          // 결승선 가까울수록 1
            float leaderSpeed = 0f;
            if (t > 0.12f) leaderSpeed = (leaderPos - sim.PositionAt(leader, t - 0.12f)) / 0.12f;

            // 관중 들뜸: 경기 내내 흥분 → 결승선에 가까울수록 점프 폭·속도 2배
            if (track != null && track.crowd != null)
            {
                float excite;
                if (_phase == Phase.Result) excite = 0.15f;
                else excite = Mathf.Clamp01(0.30f + 0.70f * Mathf.Pow(tension, 0.8f));
                track.crowd.SetExcitement(excite);
            }

            // 오디오 믹스 (발굽 피치/볼륨 + 관중 함성)
            bool running = _phase == Phase.Racing || _phase == Phase.Cutscene;
            audioManager.UpdateMix(running ? leaderSpeed : 0f, tension, running);

            // 전광판 (0.2초마다)
            _scoreboardTimer -= udt;
            if (_scoreboardTimer <= 0f)
            {
                _scoreboardTimer = 0.2f;
                RacerData lr = sim.racers[leader];
                float remain = Mathf.Max(0f, RaceSimulation.TrackLength - leaderPos);
                track.UpdateScoreboard("1위  " + lr.number + "번 " + lr.displayName, remain, true);
            }
        }
    }
}
