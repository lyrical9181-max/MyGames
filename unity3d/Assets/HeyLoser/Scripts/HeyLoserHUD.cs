using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UI;

namespace HeyLoser
{
    /// <summary>
    /// 방송국 스타일 HUD (1920×1080 기준, CanvasScaler 자동 스케일).
    ///
    ///  · 상단:  ● LIVE + 경주명 "제1회 헤이루저 월드컵" + 타이머 + 남은 거리("남은 320m") + [소리] [다시하기]
    ///  · 하단:  TV 스타일 순위 바 — 1~8 번호 배지가 실시간 순위대로 미끄러지며 역전 이동
    ///  · 중앙:  카운트다운(3·2·1·GO!) / 필살기 배너 / 패널티 배너
    ///  · 결승:  "HEY LOSER!" 결과 화면 (꼴찌 하이라이트 + 전체 순위표 + 다시하기)
    ///
    /// 모든 위젯은 EnsureUi() 에서 코드로 생성되므로 씬에 미리 배치돼 있지 않아도 동작한다.
    /// </summary>
    [DisallowMultipleComponent]
    public class HeyLoserHUD : MonoBehaviour
    {
        [Header("연결")]
        public RaceEngine engine;
        public RaceTrackBuilder track;
        public Canvas canvas;
        public CanvasGroup canvasGroup;
        public string raceTitle = "제1회 헤이루저 월드컵";

        [Header("색")]
        public Color liveRed = new Color(0.93f, 0.15f, 0.15f, 1f);
        public Color gold = new Color(1f, 0.84f, 0.28f, 1f);
        public Color panelDark = new Color(0.03f, 0.05f, 0.11f, 0.86f);

        public event Action RestartRequested;
        public event Action MuteToggleRequested;

        // ── 위젯 ─────────────────────────────────────────────
        private Text _liveText, _titleText, _timerText, _distanceText, _muteText, _restartText;
        private Text _countdownText;
        private CanvasGroup _countdownGroup;
        private Text _bannerTitle, _bannerSub;
        private Image _bannerBg;
        private CanvasGroup _bannerGroup;
        private Text _penaltyText;
        private CanvasGroup _penaltyGroup;
        private GameObject _resultPanel;
        private CanvasGroup _resultGroup;
        private Text _resultTitle, _resultLoser, _resultTable, _resultHint;
        private RectTransform _rankBar;
        private readonly List<RectTransform> _slots = new List<RectTransform>();
        private readonly List<Image> _slotBadges = new List<Image>();
        private readonly List<Text> _slotNumbers = new List<Text>();
        private readonly List<Text> _slotNames = new List<Text>();
        private readonly List<Image> _slotHighlight = new List<Image>();
        private readonly List<float> _slotX = new List<float>();
        private readonly List<float> _slotTargetX = new List<float>();

        private float _bannerTimer;
        private float _bannerDur = 1.8f;
        private float _penaltyTimer;
        private float _penaltyDur = 1.5f;
        private float _countdownTimer;
        private bool _uiReady;
        private bool _resultVisible;
        private readonly int[] _rankOrder = new int[RacerCatalog.Count];
        private readonly int[] _rankOf = new int[RacerCatalog.Count + 1];
        private const float SlotSpacing = 152f;

        private void Awake()
        {
            EnsureUi();
        }

        // ─────────────────────────────────────────────────────────
        //  UI 코드 생성
        // ─────────────────────────────────────────────────────────
        public void EnsureUi()
        {
            if (_uiReady) return;
            if (canvas == null)
            {
                canvas = GetComponent<Canvas>();
                if (canvas == null) canvas = GetComponentInParent<Canvas>();
                if (canvas == null)
                {
                    GameObject cgo = new GameObject("HUDCanvas", typeof(RectTransform));
                    cgo.transform.SetParent(transform, false);
                    canvas = cgo.AddComponent<Canvas>();
                    canvas.renderMode = RenderMode.ScreenSpaceOverlay;
                    canvas.sortingOrder = 100;
                    CanvasScaler cs = cgo.AddComponent<CanvasScaler>();
                    cs.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
                    cs.referenceResolution = new Vector2(1920f, 1080f);
                    cs.matchWidthOrHeight = 0.5f;
                    cgo.AddComponent<GraphicRaycaster>();
                }
            }
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.sortingOrder = Mathf.Max(canvas.sortingOrder, 100);
            RectTransform root = canvas.GetComponent<RectTransform>();
            if (root == null) root = canvas.gameObject.AddComponent<RectTransform>();
            if (canvasGroup == null)
            {
                canvasGroup = canvas.GetComponent<CanvasGroup>();
                if (canvasGroup == null) canvasGroup = canvas.gameObject.AddComponent<CanvasGroup>();
            }
            Font font = UiFont.Get();
            Color white = Color.white;

            // ── 상단 바 ─────────────────────────────────────────
            RectTransform topBar = MakeRect("TopBar", root, new Vector2(0f, 1f), new Vector2(1f, 1f), new Vector2(0.5f, 1f), new Vector2(0f, 0f), new Vector2(0f, 112f));
            Image topBg = MakeImage("TopBarBg", topBar, new Color(0.02f, 0.04f, 0.10f, 0.82f), new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            topBg.raycastTarget = false;

            // LIVE 배지
            RectTransform liveRect = MakeRect("LiveBadge", topBar, new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(28f, 2f), new Vector2(168f, 62f));
            Image liveBg = liveRect.gameObject.AddComponent<Image>();
            liveBg.color = liveRed;
            liveBg.raycastTarget = false;
            _liveText = MakeText("LiveText", liveRect, font, 40, TextAnchor.MiddleCenter, Color.white, "● LIVE", new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            _liveText.fontStyle = FontStyle.Bold;

            // 경주명
            _titleText = MakeText("RaceTitle", topBar, font, 40, TextAnchor.MiddleLeft, new Color(1f, 0.97f, 0.86f), raceTitle,
                new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(224f, 14f), new Vector2(760f, 56f));
            _titleText.fontStyle = FontStyle.Bold;
            Text sub = MakeText("RaceSub", topBar, font, 22, TextAnchor.MiddleLeft, new Color(0.72f, 0.82f, 1f, 0.95f), "HEY LOSER 3D BROADCAST",
                new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(226f, -32f), new Vector2(520f, 30f));

            // 타이머 / 남은 거리 (중앙)
            _timerText = MakeText("TimerText", topBar, font, 44, TextAnchor.MiddleCenter, Color.white, "00:00.00",
                new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-10f, 14f), new Vector2(320f, 56f));
            _timerText.fontStyle = FontStyle.Bold;
            _distanceText = MakeText("DistanceText", topBar, font, 28, TextAnchor.MiddleCenter, gold, "남은 거리 1000m",
                new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(-10f, -30f), new Vector2(420f, 36f));

            // 오른쪽 버튼: 소리 토글 / 다시하기
            Button muteBtn = MakeButton("MuteButton", topBar, font, "소리 ON", 28,
                new Vector2(1f, 0.5f), new Vector2(1f, 0.5f), new Vector2(1f, 0.5f), new Vector2(-28f, 2f), new Vector2(196f, 62f),
                new Color(0.12f, 0.20f, 0.42f, 0.95f), Color.white, out _muteText);
            muteBtn.onClick.AddListener(delegate { if (MuteToggleRequested != null) MuteToggleRequested(); });
            Button restartBtn = MakeButton("RestartButton", topBar, font, "다시하기", 28,
                new Vector2(1f, 0.5f), new Vector2(1f, 0.5f), new Vector2(1f, 0.5f), new Vector2(-236f, 2f), new Vector2(196f, 62f),
                new Color(0.42f, 0.14f, 0.16f, 0.95f), Color.white, out _restartText);
            restartBtn.onClick.AddListener(delegate { if (RestartRequested != null) RestartRequested(); });

            // ── 하단 순위 바 (TV 스타일 1~8 번호 배지) ────────────
            _rankBar = MakeRect("RankBar", root, new Vector2(0.5f, 0f), new Vector2(0.5f, 0f), new Vector2(0.5f, 0f), new Vector2(0f, 22f), new Vector2(1300f, 104f));
            Image barBg = MakeImage("RankBarBg", _rankBar, new Color(0.02f, 0.04f, 0.10f, 0.78f), new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            barBg.raycastTarget = false;

            for (int i = 0; i < RacerCatalog.Count; i++)
            {
                RacerData r = RacerCatalog.ByIndex(i);
                RectTransform slot = MakeRect("RankSlot_" + (i + 1), _rankBar, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), Vector2.zero, new Vector2(140f, 86f));
                Image hl = MakeImage("Highlight", slot, new Color(1f, 1f, 1f, 0.06f), new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
                hl.raycastTarget = false;

                Image badge = MakeImage("Badge", slot, r.color, new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(8f, 0f), new Vector2(58f, 58f));
                badge.raycastTarget = false;
                badge.preserveAspect = true;
                Text num = MakeText("Number", badge.rectTransform, font, 36, TextAnchor.MiddleCenter, Color.white, r.number.ToString(),
                    new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
                num.fontStyle = FontStyle.Bold;

                Text nm = MakeText("Name", slot, font, 22, TextAnchor.MiddleLeft, new Color(0.95f, 0.97f, 1f), r.displayName,
                    new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(0f, 0.5f), new Vector2(72f, 0f), new Vector2(72f, 30f));
                nm.fontStyle = FontStyle.Bold;

                _slots.Add(slot);
                _slotBadges.Add(badge);
                _slotNumbers.Add(num);
                _slotNames.Add(nm);
                _slotHighlight.Add(hl);
                float x = (i - (RacerCatalog.Count - 1) * 0.5f) * SlotSpacing;
                _slotX.Add(x);
                _slotTargetX.Add(x);
                slot.anchoredPosition = new Vector2(x, 0f);
            }

            // ── 카운트다운 ────────────────────────────────────────
            RectTransform cdRect = MakeRect("Countdown", root, new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(0f, 120f), new Vector2(900f, 320f));
            _countdownGroup = cdRect.gameObject.AddComponent<CanvasGroup>();
            _countdownGroup.alpha = 0f;
            _countdownGroup.blocksRaycasts = false;
            _countdownText = MakeText("CountdownText", cdRect, font, 210, TextAnchor.MiddleCenter, Color.white, "", new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            _countdownText.fontStyle = FontStyle.Bold;

            // ── 필살기 배너 ───────────────────────────────────────
            RectTransform bnRect = MakeRect("UltimateBanner", root, new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0f, -128f), new Vector2(1180f, 112f));
            _bannerGroup = bnRect.gameObject.AddComponent<CanvasGroup>();
            _bannerGroup.alpha = 0f;
            _bannerGroup.blocksRaycasts = false;
            _bannerBg = MakeImage("BannerBg", bnRect, new Color(0.05f, 0.03f, 0.10f, 0.82f), new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            _bannerBg.raycastTarget = false;
            _bannerTitle = MakeText("BannerTitle", bnRect, font, 58, TextAnchor.MiddleCenter, gold, "", new Vector2(0f, 0f), new Vector2(1f, 1f), new Vector2(0.5f, 0.5f), new Vector2(0f, 14f), Vector2.zero);
            _bannerTitle.fontStyle = FontStyle.Bold;
            _bannerSub = MakeText("BannerSub", bnRect, font, 24, TextAnchor.MiddleCenter, new Color(1f, 1f, 1f, 0.85f), "", new Vector2(0f, 0f), new Vector2(1f, 1f), new Vector2(0.5f, 0.5f), new Vector2(0f, -34f), Vector2.zero);

            // ── 패널티 배너 ───────────────────────────────────────
            RectTransform pnRect = MakeRect("PenaltyBanner", root, new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0f, -248f), new Vector2(900f, 58f));
            _penaltyGroup = pnRect.gameObject.AddComponent<CanvasGroup>();
            _penaltyGroup.alpha = 0f;
            _penaltyGroup.blocksRaycasts = false;
            Image pnBg = MakeImage("PenaltyBg", pnRect, new Color(0.16f, 0.05f, 0.08f, 0.80f), new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            pnBg.raycastTarget = false;
            _penaltyText = MakeText("PenaltyText", pnRect, font, 34, TextAnchor.MiddleCenter, new Color(1f, 0.72f, 0.68f), "", new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            _penaltyText.fontStyle = FontStyle.Bold;

            // ── 결과 패널 ─────────────────────────────────────────
            RectTransform resRect = MakeRect("ResultPanel", root, new Vector2(0f, 0f), new Vector2(1f, 1f), new Vector2(0.5f, 0.5f), Vector2.zero, Vector2.zero);
            _resultPanel = resRect.gameObject;
            _resultGroup = _resultPanel.AddComponent<CanvasGroup>();
            Image resBg = MakeImage("ResultBg", resRect, new Color(0.01f, 0.02f, 0.06f, 0.80f), new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            resBg.raycastTarget = true;

            _resultTitle = MakeText("ResultTitle", resRect, font, 128, TextAnchor.MiddleCenter, gold, "HEY LOSER!", new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0f, -46f), new Vector2(1300f, 150f));
            _resultTitle.fontStyle = FontStyle.Bold;
            _resultLoser = MakeText("ResultLoser", resRect, font, 44, TextAnchor.MiddleCenter, new Color(1f, 0.55f, 0.5f), "", new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0.5f, 1f), new Vector2(0f, -196f), new Vector2(1300f, 60f));
            _resultLoser.fontStyle = FontStyle.Bold;
            _resultTable = MakeText("ResultTable", resRect, font, 34, TextAnchor.UpperCenter, Color.white, "", new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(0.5f, 0.5f), new Vector2(0f, -10f), new Vector2(1100f, 420f));
            _resultTable.lineSpacing = 1.25f;
            Button again = MakeButton("PlayAgainButton", resRect, font, "다시하기  (Space)", 40,
                new Vector2(0.5f, 0f), new Vector2(0.5f, 0f), new Vector2(0.5f, 0f), new Vector2(0f, 70f), new Vector2(460f, 92f),
                new Color(0.90f, 0.62f, 0.12f, 0.98f), new Color(0.06f, 0.05f, 0.02f), out _resultHint);
            again.onClick.AddListener(delegate { if (RestartRequested != null) RestartRequested(); });

            _resultPanel.SetActive(false);
            _uiReady = true;
        }

        // ── UI 생성 헬퍼 ────────────────────────────────────────
        private static RectTransform MakeRect(string name, Transform parent, Vector2 anchorMin, Vector2 anchorMax, Vector2 pivot, Vector2 anchoredPos, Vector2 size)
        {
            GameObject go = new GameObject(name, typeof(RectTransform));
            go.transform.SetParent(parent, false);
            RectTransform rt = go.GetComponent<RectTransform>();
            rt.anchorMin = anchorMin;
            rt.anchorMax = anchorMax;
            rt.pivot = pivot;
            rt.anchoredPosition = anchoredPos;
            rt.sizeDelta = size;
            return rt;
        }

        private static RectTransform MakeRect(string name, Transform parent, Vector2 anchorMin, Vector2 anchorMax, Vector2 anchoredPos, Vector2 size)
        {
            return MakeRect(name, parent, anchorMin, anchorMax, new Vector2(0.5f, 0.5f), anchoredPos, size);
        }

        private static Image MakeImage(string name, Transform parent, Color color, Vector2 anchorMin, Vector2 anchorMax, Vector2 anchoredPos, Vector2 size)
        {
            RectTransform rt = MakeRect(name, parent, anchorMin, anchorMax, new Vector2(0.5f, 0.5f), anchoredPos, size);
            Image img = rt.gameObject.AddComponent<Image>();
            img.color = color;
            img.raycastTarget = false;
            return img;
        }

        private static Text MakeText(string name, Transform parent, Font font, int size, TextAnchor align, Color color, string text, Vector2 anchorMin, Vector2 anchorMax, Vector2 anchoredPos, Vector2 rectSize)
        {
            RectTransform rt = MakeRect(name, parent, anchorMin, anchorMax, new Vector2(0.5f, 0.5f), anchoredPos, rectSize);
            Text t = rt.gameObject.AddComponent<Text>();
            t.font = font;
            t.fontSize = size;
            t.alignment = align;
            t.color = color;
            t.text = text;
            t.raycastTarget = false;
            t.horizontalOverflow = HorizontalWrapMode.Overflow;
            t.verticalOverflow = VerticalWrapMode.Overflow;
            return t;
        }

        private static Text MakeText(string name, Transform parent, Font font, int size, TextAnchor align, Color color, string text, Vector2 anchorMin, Vector2 anchorMax, Vector2 pivot, Vector2 anchoredPos, Vector2 rectSize)
        {
            RectTransform rt = MakeRect(name, parent, anchorMin, anchorMax, pivot, anchoredPos, rectSize);
            Text t = rt.gameObject.AddComponent<Text>();
            t.font = font;
            t.fontSize = size;
            t.alignment = align;
            t.color = color;
            t.text = text;
            t.raycastTarget = false;
            t.horizontalOverflow = HorizontalWrapMode.Overflow;
            t.verticalOverflow = VerticalWrapMode.Overflow;
            return t;
        }

        private static Button MakeButton(string name, Transform parent, Font font, string label, int fontSize, Vector2 anchorMin, Vector2 anchorMax, Vector2 pivot, Vector2 anchoredPos, Vector2 size, Color bg, Color labelColor, out Text labelText)
        {
            RectTransform rt = MakeRect(name, parent, anchorMin, anchorMax, pivot, anchoredPos, size);
            Image img = rt.gameObject.AddComponent<Image>();
            img.color = bg;
            img.raycastTarget = true;
            Button b = rt.gameObject.AddComponent<Button>();
            b.targetGraphic = img;
            labelText = MakeText("Label", rt, font, fontSize, TextAnchor.MiddleCenter, labelColor, label, new Vector2(0f, 0f), new Vector2(1f, 1f), Vector2.zero, Vector2.zero);
            labelText.fontStyle = FontStyle.Bold;
            return b;
        }

        // ─────────────────────────────────────────────────────────
        //  외부에서 호출하는 표시 함수들
        // ─────────────────────────────────────────────────────────
        public void SetRaceTitle(string title)
        {
            raceTitle = title;
            if (_titleText != null) _titleText.text = title;
        }

        public void SetMuted(bool muted)
        {
            if (_muteText != null) _muteText.text = muted ? "소리 OFF" : "소리 ON";
        }

        public void ShowCountdown(string text, Color color, float seconds)
        {
            EnsureUi();
            _countdownText.text = text;
            _countdownText.color = color;
            _countdownTimer = seconds;
        }

        public void HideCountdown()
        {
            _countdownTimer = 0f;
        }

        public void HideResult()
        {
            _resultVisible = false;
            if (_resultPanel != null) _resultPanel.SetActive(false);
        }

        public void ShowUltimateBanner(RacerData racer, RaceEvent ev)
        {
            EnsureUi();
            if (racer == null || ev == null) return;
            _bannerTitle.text = "★ " + ev.title + "  ·  " + racer.displayName + " " + (ev.passes > 0 ? ev.passes + "명 추월!" : "폭주!");
            _bannerTitle.color = Color.Lerp(racer.accentColor, Color.white, 0.35f);
            _bannerSub.text = racer.number + "번 " + racer.displayName + " — " + racer.skillDesc;
            _bannerBg.color = new Color(racer.color.r * 0.35f, racer.color.g * 0.35f, racer.color.b * 0.35f, 0.86f);
            _bannerDur = Mathf.Clamp(ev.duration + 1.2f, 1.5f, 2.6f);
            _bannerTimer = _bannerDur;
        }

        public void ShowPenaltyBanner(RacerData racer, RaceEvent ev)
        {
            EnsureUi();
            if (racer == null || ev == null) return;
            _penaltyText.text = "× " + racer.displayName + " — " + ev.title;
            _penaltyDur = Mathf.Clamp(ev.duration + 0.6f, 1.2f, 2.2f);
            _penaltyTimer = _penaltyDur;
        }

        public void ShowResult(RaceSimulation sim)
        {
            EnsureUi();
            _resultVisible = true;
            _resultPanel.SetActive(true);
            _resultGroup.alpha = 0f;

            int lastIdx = sim.finishOrder[sim.finishOrder.Length - 1];
            RacerData loser = sim.racers[lastIdx];
            _resultLoser.text = "오늘의 영예의 꼴찌  ·  " + loser.number + "번 " + loser.displayName + "  (" + loser.title + ")";

            System.Text.StringBuilder sb = new System.Text.StringBuilder();
            for (int k = 0; k < sim.finishOrder.Length; k++)
            {
                int idx = sim.finishOrder[k];
                RacerData r = sim.racers[idx];
                string medal = k == 0 ? "★ 1위" : (k == sim.finishOrder.Length - 1 ? "꼴찌" : (k + 1) + "위");
                sb.Append("<color=#").Append(r.hexColor).Append(">■</color>  ");
                sb.Append(string.Format("{0,-4}  {1}번  {2}   —   {3:0.00}초", medal, r.number, r.displayName, sim.finishTimes[idx]));
                if (k < sim.finishOrder.Length - 1) sb.Append('\n');
            }
            _resultTable.text = sb.ToString();
        }

        // ─────────────────────────────────────────────────────────
        //  매 프레임 갱신
        // ─────────────────────────────────────────────────────────
        private void Update()
        {
            if (!_uiReady) return;
            float udt = Time.unscaledDeltaTime;

            // LIVE 점멸
            if (_liveText != null)
            {
                float a = 0.72f + 0.28f * Mathf.Sin(Time.unscaledTime * 6f);
                _liveText.color = new Color(1f, 1f, 1f, a);
            }

            // 타이머/거리 + 순위 바
            if (engine != null && engine.Simulation != null)
            {
                RaceSimulation sim = engine.Simulation;
                float t = engine.RaceTime;
                int minutes = (int)(t / 60f);
                float seconds = t - minutes * 60f;
                if (_timerText != null) _timerText.text = string.Format("{0:00}:{1:00.00}", minutes, seconds);

                sim.FillRanks(t, _rankOrder, _rankOf);
                int leader = _rankOrder[0];
                float leaderPos = sim.PositionAt(leader, t);
                float remain = Mathf.Max(0f, RaceSimulation.TrackLength - leaderPos);
                if (_distanceText != null) _distanceText.text = "남은 " + Mathf.CeilToInt(remain) + "m";

                // 슬롯 위치 목표: 현재 순위 위치
                for (int r = 0; r < RacerCatalog.Count; r++)
                {
                    int rank = _rankOf[r + 1] - 1;                 // 0-based
                    _slotTargetX[r] = (rank - (RacerCatalog.Count - 1) * 0.5f) * SlotSpacing;
                }
                for (int r = 0; r < _slots.Count; r++)
                {
                    float x = Mathf.Lerp(_slotX[r], _slotTargetX[r], 1f - Mathf.Exp(-9f * udt));
                    _slotX[r] = x;
                    _slots[r].anchoredPosition = new Vector2(x, 0f);
                    bool top3 = _rankOf[r + 1] <= 3;
                    _slotHighlight[r].color = top3 ? new Color(1f, 0.86f, 0.35f, 0.20f) : new Color(1f, 1f, 1f, 0.05f);
                }
            }

            // 카운트다운 페이드
            if (_countdownGroup != null)
            {
                _countdownTimer -= udt;
                float target = _countdownTimer > 0f ? 1f : 0f;
                _countdownGroup.alpha = Mathf.MoveTowards(_countdownGroup.alpha, target, udt * 7f);
                if (_countdownTimer > 0f)
                {
                    float k = Mathf.Clamp01(_countdownTimer / 0.9f);
                    _countdownText.rectTransform.localScale = Vector3.one * Mathf.Lerp(1.35f, 1f, Mathf.Clamp01(1f - k + 0.4f));
                }
            }

            // 필살기 배너 페이드
            if (_bannerGroup != null)
            {
                _bannerTimer -= udt;
                float target = _bannerTimer > 0f ? 1f : 0f;
                _bannerGroup.alpha = Mathf.MoveTowards(_bannerGroup.alpha, target, udt * 6f);
            }
            // 패널티 배너 페이드
            if (_penaltyGroup != null)
            {
                _penaltyTimer -= udt;
                float target = _penaltyTimer > 0f ? 1f : 0f;
                _penaltyGroup.alpha = Mathf.MoveTowards(_penaltyGroup.alpha, target, udt * 6f);
            }
            // 결과 패널 페이드
            if (_resultVisible && _resultGroup != null)
            {
                _resultGroup.alpha = Mathf.MoveTowards(_resultGroup.alpha, 1f, udt * 2.5f);
            }
        }
    }
}
