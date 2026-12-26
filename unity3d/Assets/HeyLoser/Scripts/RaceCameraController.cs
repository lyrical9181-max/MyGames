using UnityEngine;

namespace HeyLoser
{
    /// <summary>
    /// 진짜 경마 TV 중계 카메라 — "한 화면에 전원이 다 나올 필요 없다. 선두 그룹만 크게."
    ///
    ///  1) 기본(LeadPack): 1~3위 선두 그룹만 큼직하게 담는 낮은 3/4 측면 추적 앵글.
    ///       뒤처진 5~8위는 자연스럽게 화면 밖으로 빠지고, 순위는 HUD 순위 바에서 확인.
    ///  2) 필살기/역전 포커스(UltimateFocus): 컷신이 끝난 직후, 필살기를 터뜨린 선수에게
    ///       빠르게 휩팬·줌 전환 → 폭풍 가속으로 선두 그룹을 제치며 화면으로 치고 들어오는 클로즈업.
    ///  3) 결승선 150m 전(PhotoFinish): 선두 1~2마리를 바짝 당긴 포토피니시 앵글 + 슬로모션(0.45배속).
    ///  4) Intro: 출발 게이트를 천천히 밀고 들어가는 와이드 샷 / Result: 결승선 주변 천천히 회전.
    ///
    /// 슬로모션은 RequestedTimeScale 을 RaceGameManager 가 엔진 playbackSpeed 에 넣어 실행한다.
    /// </summary>
    [DisallowMultipleComponent]
    public class RaceCameraController : MonoBehaviour
    {
        public enum ShotMode { Intro, LeadPack, UltimateFocus, PhotoFinish, Result }

        [Header("연결")]
        public Camera cam;
        public RaceEngine engine;
        public RaceTrackBuilder track;
        public Transform[] racerRoots;         // 레이서 인덱스 순서의 루트 Transform

        [Header("선두 그룹 추적 (LeadPack)")]
        public float sideDistance = 18.5f;      // -X 쪽(트랙 옆)에서 바라봄
        public float camHeight = 4.8f;
        public float packBackOffset = 4.5f;     // 선두 그룹 중심보다 살짝 뒤
        public float lookAhead = 9f;            // 앞쪽(진행 방향) 응시
        public float lookHeight = 2.2f;
        public float fovLeadPack = 31f;
        public float followSmoothTime = 0.20f;

        [Header("필살기 포커스")]
        public float focusSideDistance = 13.0f;
        public float focusHeight = 3.4f;
        public float focusBackOffset = 1.5f;
        public float focusLookAhead = 4.5f;
        public float fovFocus = 26f;
        public float focusSmoothTime = 0.11f;
        public float focusMinSeconds = 1.9f;
        public float focusExtraSeconds = 0.8f;

        [Header("결승선 포토피니시")]
        public float photoFinishDistance = 150f;   // 선두가 결승선까지 이 거리 이내면 진입
        public float slowMotionScale = 0.45f;
        public float photoSideDistance = 11.0f;
        public float photoHeight = 2.9f;
        public float photoBackOffset = 5.5f;
        public float fovPhoto = 29f;

        [Header("인트로 / 결과")]
        public Vector3 introPosA = new Vector3(-46f, 21f, -46f);
        public Vector3 introPosB = new Vector3(-27f, 9.5f, -15f);
        public Vector3 introLookA = new Vector3(0f, 5f, 26f);
        public Vector3 introLookB = new Vector3(0f, 4.2f, 34f);
        public float fovIntro = 44f;

        public ShotMode Mode { get; private set; }
        public int FocusRacer { get; private set; }
        public float RequestedTimeScale { get { return Mode == ShotMode.PhotoFinish ? slowMotionScale : 1f; } }
        public bool IsPhotoFinish { get { return Mode == ShotMode.PhotoFinish; } }

        private Vector3 _camPos;
        private Vector3 _camVel;
        private Vector3 _lookAt;
        private Vector3 _lookVel;
        private float _fov = 40f;
        private float _focusUntilRaceTime;
        private float _shakeAmp;
        private float _shakeTime;
        private float _shakeDur;
        private float _introStartClock;
        private float _resultClock;
        private float _resultAngle;
        private bool _snapNext;

        private int[] _rankOrder;
        private int[] _rankOf;
        private float _photoEnterClock;

        private void Awake()
        {
            if (cam == null) cam = GetComponent<Camera>();
            int n = RacerCatalog.Count;
            _rankOrder = new int[n];
            _rankOf = new int[n + 1];
        }

        private void Start()
        {
            ApplyCameraBasics();
        }

        public void ApplyCameraBasics()
        {
            if (cam == null) return;
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = track != null ? track.skyColor : new Color(0.36f, 0.63f, 0.95f, 1f);
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 2600f;
            cam.fieldOfView = _fov;
        }

        // ─────────────────────────────────────────────────────────
        //  외부 제어
        // ─────────────────────────────────────────────────────────
        public void ResetToIntro(bool snap)
        {
            Mode = ShotMode.Intro;
            _introStartClock = Time.unscaledTime;
            _shakeAmp = 0f;
            _shakeTime = 0f;
            if (snap) _snapNext = true;
        }

        public void OnRaceStarted()
        {
            if (Mode == ShotMode.Intro || Mode == ShotMode.Result) Mode = ShotMode.LeadPack;
            _snapNext = false;
        }

        /// <summary>필살기 컷신 종료 직후 호출 — 해당 선수에게 빠르게 휩팬·줌인.</summary>
        public void FocusUltimate(int racerIndex, float surgeDuration)
        {
            if (engine == null || engine.Simulation == null) return;
            if (Mode == ShotMode.Result) return;
            FocusRacer = racerIndex;
            Mode = ShotMode.UltimateFocus;
            float hold = Mathf.Max(focusMinSeconds, surgeDuration + focusExtraSeconds);
            _focusUntilRaceTime = engine.RaceTime + hold;
            Shake(0.10f, 0.25f);
        }

        public void OnRaceComplete()
        {
            Mode = ShotMode.Result;
            _resultClock = Time.unscaledTime;
            _resultAngle = 0.6f;
        }

        public void Shake(float amplitude, float duration)
        {
            if (amplitude >= _shakeAmp || _shakeTime <= 0f)
            {
                _shakeAmp = amplitude;
                _shakeDur = Mathf.Max(0.05f, duration);
                _shakeTime = _shakeDur;
            }
        }

        // ─────────────────────────────────────────────────────────
        //  카메라 무빙
        // ─────────────────────────────────────────────────────────
        private void LateUpdate()
        {
            if (cam == null) cam = GetComponent<Camera>();
            if (cam == null) return;
            float udt = Time.unscaledDeltaTime;

            if (engine == null || engine.Simulation == null)
            {
                UpdateIntro(udt, true);
                return;
            }

            RaceSimulation sim = engine.Simulation;
            float t = engine.RaceTime;
            sim.FillRanks(t, _rankOrder, _rankOf);
            int leader = _rankOrder[0];
            float leaderPos = sim.PositionAt(leader, t);
            float leaderRemain = RaceSimulation.TrackLength - leaderPos;

            // 모드 전이
            if (Mode == ShotMode.Intro && engine.IsRunning) Mode = ShotMode.LeadPack;
            if (Mode == ShotMode.LeadPack)
            {
                if (leaderRemain <= photoFinishDistance)
                {
                    Mode = ShotMode.PhotoFinish;
                    _photoEnterClock = Time.unscaledTime;
                    Shake(0.06f, 0.2f);
                }
            }
            else if (Mode == ShotMode.UltimateFocus)
            {
                if (t >= _focusUntilRaceTime)
                {
                    Mode = leaderRemain <= photoFinishDistance ? ShotMode.PhotoFinish : ShotMode.LeadPack;
                    if (Mode == ShotMode.PhotoFinish) _photoEnterClock = Time.unscaledTime;
                }
            }
            if (Mode == ShotMode.PhotoFinish && engine.IsComplete)
            {
                Mode = ShotMode.Result;
                _resultClock = Time.unscaledTime;
                _resultAngle = 0.6f;
            }

            switch (Mode)
            {
                case ShotMode.Intro:
                    UpdateIntro(udt, false);
                    break;
                case ShotMode.LeadPack:
                    UpdateLeadPack(sim, t, udt);
                    break;
                case ShotMode.UltimateFocus:
                    UpdateUltimateFocus(sim, t, udt);
                    break;
                case ShotMode.PhotoFinish:
                    UpdatePhotoFinish(sim, t, udt);
                    break;
                case ShotMode.Result:
                    UpdateResult(sim, t, udt);
                    break;
            }

            ApplyPose(udt);
        }

        private float RacerX(int racerIndex)
        {
            if (racerRoots != null && racerIndex >= 0 && racerIndex < racerRoots.Length && racerRoots[racerIndex] != null)
            {
                return racerRoots[racerIndex].position.x;
            }
            if (track != null) return track.LaneX(racerIndex);
            return (racerIndex - (RacerCatalog.Count - 1) * 0.5f) * 5f;
        }

        private float RacerZ(int racerIndex)
        {
            if (racerRoots != null && racerIndex >= 0 && racerIndex < racerRoots.Length && racerRoots[racerIndex] != null)
            {
                return racerRoots[racerIndex].position.z;
            }
            return engine != null && engine.Simulation != null ? engine.Simulation.PositionAt(racerIndex, engine.RaceTime) : 0f;
        }

        private void UpdateIntro(float udt, bool noEngine)
        {
            float period = 9f;
            float k = Mathf.PingPong((Time.unscaledTime - _introStartClock) / period, 1f);
            float e = k * k * (3f - 2f * k);
            Vector3 pos = Vector3.Lerp(introPosA, introPosB, e);
            Vector3 look = Vector3.Lerp(introLookA, introLookB, e);
            float damp = _snapNext ? 0f : 0.35f;
            _camPos = Vector3.SmoothDamp(_camPos, pos, ref _camVel, damp, 500f, udt);
            _lookAt = Vector3.SmoothDamp(_lookAt, look, ref _lookVel, damp, 500f, udt);
            _fov = Mathf.Lerp(_fov, Mathf.Lerp(fovIntro, fovIntro * 0.82f, e), 1f - Mathf.Exp(-4f * udt));
            if (_snapNext) { _camPos = pos; _lookAt = look; }
        }

        private void UpdateLeadPack(RaceSimulation sim, float t, float udt)
        {
            int r0 = _rankOrder[0];
            int r1 = _rankOrder[1];
            int r2 = _rankOrder[2];
            float z0 = sim.PositionAt(r0, t);
            float z1 = sim.PositionAt(r1, t);
            float z2 = sim.PositionAt(r2, t);
            // 1~3위 그룹 중심 (3위가 너무 멀면 가중치를 줄여 선두에 바짝 붙는다)
            float gap13 = Mathf.Max(0f, z0 - z2);
            float w2 = Mathf.Clamp01(1f - (gap13 - 18f) / 40f) * 0.33f;
            float groupZ = z0 * (1f - 0.30f - w2) + z1 * 0.30f + z2 * w2;
            float groupX = (RacerX(r0) * 0.55f + RacerX(r1) * 0.30f + RacerX(r2) * 0.15f);
            groupX = Mathf.Clamp(groupX, -14f, 14f);

            // 선두 속도에 비례한 살짝 앞선 응시 + 카메라 위치
            float leadSpeed = 0f;
            if (t > 0.15f)
            {
                leadSpeed = (sim.PositionAt(r0, t) - sim.PositionAt(r0, t - 0.12f)) / 0.12f;
            }
            float surge = Mathf.Clamp01((leadSpeed - 55f) / 80f);   // 선두가 폭주 중이면 살짝 더 벌려 담는다

            Vector3 desiredPos = new Vector3(
                groupX - (sideDistance + surge * 4f),
                camHeight + surge * 0.8f,
                groupZ - packBackOffset - surge * 2f);
            Vector3 desiredLook = new Vector3(groupX + 1.0f, lookHeight, groupZ + lookAhead + surge * 3f);

            _camPos = Vector3.SmoothDamp(_camPos, desiredPos, ref _camVel, followSmoothTime, 400f, udt);
            _lookAt = Vector3.SmoothDamp(_lookAt, desiredLook, ref _lookVel, followSmoothTime * 0.85f, 400f, udt);
            _fov = Mathf.Lerp(_fov, fovLeadPack, 1f - Mathf.Exp(-3.5f * udt));
        }

        private void UpdateUltimateFocus(RaceSimulation sim, float t, float udt)
        {
            int r = Mathf.Clamp(FocusRacer, 0, RacerCatalog.Count - 1);
            float rx = RacerX(r);
            float rz = sim.PositionAt(r, t);
            Vector3 desiredPos = new Vector3(rx - focusSideDistance, focusHeight, rz - focusBackOffset);
            Vector3 desiredLook = new Vector3(rx + 0.5f, 2.0f, rz + focusLookAhead);
            _camPos = Vector3.SmoothDamp(_camPos, desiredPos, ref _camVel, focusSmoothTime, 900f, udt);
            _lookAt = Vector3.SmoothDamp(_lookAt, desiredLook, ref _lookVel, focusSmoothTime, 900f, udt);
            _fov = Mathf.Lerp(_fov, fovFocus, 1f - Mathf.Exp(-9f * udt));
        }

        private void UpdatePhotoFinish(RaceSimulation sim, float t, float udt)
        {
            int r0 = _rankOrder[0];
            int r1 = _rankOrder[1];
            float z0 = sim.PositionAt(r0, t);
            float z1 = sim.PositionAt(r1, t);
            float midZ = (z0 + z1) * 0.5f;
            float midX = (RacerX(r0) + RacerX(r1)) * 0.5f;
            midX = Mathf.Clamp(midX, -12f, 12f);

            // 결승선을 살짝 포함해서 응시
            float focusZ = Mathf.Min(midZ + 2f, RaceSimulation.TrackLength + 1f);
            Vector3 desiredPos = new Vector3(midX - photoSideDistance, photoHeight, midZ - photoBackOffset);
            Vector3 desiredLook = new Vector3(midX, 1.9f, focusZ + 3.5f);

            _camPos = Vector3.SmoothDamp(_camPos, desiredPos, ref _camVel, 0.16f, 500f, udt);
            _lookAt = Vector3.SmoothDamp(_lookAt, desiredLook, ref _lookVel, 0.14f, 500f, udt);
            _fov = Mathf.Lerp(_fov, fovPhoto, 1f - Mathf.Exp(-5f * udt));

            // 결승선 접근 중 미세한 긴장감 셰이크
            float remain = RaceSimulation.TrackLength - z0;
            if (remain < 60f)
            {
                float amt = Mathf.Lerp(0.02f, 0.07f, 1f - Mathf.Clamp01(remain / 60f));
                if (_shakeAmp < amt && _shakeTime <= 0f) { _shakeAmp = amt; _shakeDur = 0.1f; _shakeTime = 0.1f; }
            }
        }

        private void UpdateResult(RaceSimulation sim, float t, float udt)
        {
            float elapsed = Time.unscaledTime - _resultClock;
            _resultAngle += udt * 0.22f;
            int winner = sim.finishOrder[0];
            float wz = sim.PositionAt(winner, t);
            float wx = RacerX(winner);
            Vector3 center = new Vector3(wx * 0.6f, 2.0f, Mathf.Min(wz, RaceSimulation.TrackLength + 4f) - 2f);
            float radius = 22f + Mathf.Min(elapsed * 0.6f, 6f);
            Vector3 desiredPos = new Vector3(
                center.x - radius * Mathf.Cos(_resultAngle),
                7.5f + Mathf.Sin(elapsed * 0.5f) * 0.8f,
                center.z - 12f - radius * Mathf.Sin(_resultAngle) * 0.5f);
            Vector3 desiredLook = center + new Vector3(0f, 1.2f, 4f);
            _camPos = Vector3.SmoothDamp(_camPos, desiredPos, ref _camVel, 0.5f, 200f, udt);
            _lookAt = Vector3.SmoothDamp(_lookAt, desiredLook, ref _lookVel, 0.4f, 200f, udt);
            _fov = Mathf.Lerp(_fov, 36f, 1f - Mathf.Exp(-2.5f * udt));
        }

        private void ApplyPose(float udt)
        {
            // 셰이크
            Vector3 shakePos = Vector3.zero;
            float shakeRoll = 0f;
            if (_shakeTime > 0f)
            {
                _shakeTime -= udt;
                float k = Mathf.Clamp01(_shakeTime / Mathf.Max(0.01f, _shakeDur));
                float tt = Time.unscaledTime * 46f;
                shakePos = new Vector3(Mathf.PerlinNoise(tt, 0.3f) - 0.5f, Mathf.PerlinNoise(0.7f, tt) - 0.5f, 0f) * (2f * _shakeAmp * k);
                shakeRoll = (Mathf.PerlinNoise(tt, 9.1f) - 0.5f) * 2.2f * _shakeAmp * k;
            }
            Vector3 pos = _camPos + shakePos;
            transform.position = pos;
            Vector3 dir = _lookAt - pos;
            if (dir.sqrMagnitude > 1e-6f)
            {
                Quaternion q = Quaternion.LookRotation(dir.normalized, Vector3.up);
                if (shakeRoll != 0f) q = q * Quaternion.Euler(0f, 0f, shakeRoll);
                transform.rotation = q;
            }
            if (cam != null) cam.fieldOfView = _fov;
            _snapNext = false;
        }
    }
}
