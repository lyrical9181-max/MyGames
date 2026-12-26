using System;
using System.Collections;
using System.IO;
using UnityEngine;
using UnityEngine.Networking;
using UnityEngine.UI;
using UnityEngine.Video;

namespace HeyLoser
{
    /// <summary>
    /// 필살기 3초 컷신 오버레이 (화면 중앙 16:9 풀사이즈).
    ///
    ///  - StreamingAssets/Cutscenes/{key}.mp4 를 VideoPlayer 로 재생 (RenderTexture → RawImage)
    ///  - VideoPlayer.audioOutputMode = AudioSource + SetTargetAudioSource(0, cutsceneSource)
    ///      → 컷신 소리는 채널 2(CutsceneSource, volume 0.28)로만 나가고, 채널 1(해설)은 절대 건드리지 않는다.
    ///  - 우측 상단 "건너뛰기" 버튼 (Space / Enter / 클릭으로도 스킵)
    ///  - 3.4초 안전 타임아웃 — 무슨 일이 있어도 onDone 이 정확히 1번 호출된다
    ///  - 재생 실패(파일 없음·코덱 없음·Prepare 실패) 시 크래시 없이 캐릭터 누끼 + 필살기명 카드로 대체(fallback)
    ///  - 안드로이드 빌드에서는 StreamingAssets(APK 내부)을 persistentDataPath 로 복사한 뒤 재생
    /// </summary>
    [DisallowMultipleComponent]
    public class CutsceneOverlayController : MonoBehaviour
    {
        [Header("연결 (에디터 셋업 또는 런타임 자동 생성)")]
        public Canvas overlayCanvas;
        public GameObject overlayRoot;
        public CanvasGroup overlayGroup;
        public RawImage videoImage;
        public RawImage fallbackImage;
        public Text titleText;
        public Text nameText;
        public Text hintText;
        public Image accentBar;
        public Button skipButton;
        public Text skipButtonText;
        public VideoPlayer videoPlayer;
        public AudioSource cutsceneSource;      // 채널 2 (BroadcastAudioManager.CutsceneSource)
        public RenderTexture videoRenderTexture;

        [Header("타이밍")]
        [Tooltip("안전 최대 재생 시간(초) — 이 시간이 지나면 무조건 종료")] public float maxSeconds = 3.4f;
        [Tooltip("영상 재생 준비를 기다리는 최대 시간(초)")] public float prepareTimeout = 1.1f;
        [Tooltip("영상 실패 시 대체 카드를 보여주는 시간(초)")] public float fallbackHoldSeconds = 1.25f;
        public Color backdropColor = new Color(0.02f, 0.03f, 0.05f, 0.82f);
        public Color defaultAccent = new Color(1f, 0.83f, 0.25f, 1f);

        public bool IsPlaying { get; private set; }

        private Action _onFinished;
        private float _elapsed;
        private bool _videoReady;
        private bool _videoStarted;
        private bool _usingFallback;
        private bool _finishing;
        private bool _loopReached;
        private string _currentKey;
        private Coroutine _routine;
        private float _lastVideoCheck;

        public event Action<string> OnCutsceneFinished;

        private void Awake()
        {
            EnsureUi();
            EnsureVideo();
        }

        // ─────────────────────────────────────────────────────────────
        //  UI 자동 구성 (에디터 셋업 없이도 동작)
        // ─────────────────────────────────────────────────────────────
        public void EnsureUi()
        {
            if (overlayCanvas == null)
            {
                Transform existing = transform.Find("CutsceneCanvas");
                if (existing != null) overlayCanvas = existing.GetComponent<Canvas>();
                if (overlayCanvas == null)
                {
                    GameObject cgo = new GameObject("CutsceneCanvas", typeof(RectTransform));
                    cgo.transform.SetParent(transform, false);
                    overlayCanvas = cgo.AddComponent<Canvas>();
                    overlayCanvas.renderMode = RenderMode.ScreenSpaceOverlay;
                    overlayCanvas.sortingOrder = 500;
                    var scaler = cgo.AddComponent<CanvasScaler>();
                    scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
                    scaler.referenceResolution = new Vector2(1920f, 1080f);
                    scaler.matchWidthOrHeight = 0.5f;
                }
            }
            // 건너뛰기 버튼 클릭을 받으려면 캔버스에 GraphicRaycaster 가 있어야 한다
            if (overlayCanvas.GetComponent<GraphicRaycaster>() == null)
            {
                overlayCanvas.gameObject.AddComponent<GraphicRaycaster>();
            }
            if (overlayRoot == null)
            {
                Transform existing = overlayCanvas.transform.Find("CutsceneRoot");
                if (existing != null) overlayRoot = existing.gameObject;
                if (overlayRoot == null)
                {
                    overlayRoot = new GameObject("CutsceneRoot", typeof(RectTransform));
                    overlayRoot.transform.SetParent(overlayCanvas.transform, false);
                }
            }
            RectTransform rootRt = overlayRoot.GetComponent<RectTransform>();
            if (rootRt == null) rootRt = overlayRoot.AddComponent<RectTransform>();
            Stretch(rootRt);

            if (overlayGroup == null)
            {
                overlayGroup = overlayRoot.GetComponent<CanvasGroup>();
                if (overlayGroup == null) overlayGroup = overlayRoot.AddComponent<CanvasGroup>();
            }

            // 배경 (영상은 16:9, 위아래는 어두운 바)
            Transform bgT = overlayRoot.transform.Find("Backdrop");
            Image backdrop;
            if (bgT == null)
            {
                GameObject bg = new GameObject("Backdrop", typeof(RectTransform));
                bg.transform.SetParent(overlayRoot.transform, false);
                Stretch(bg.GetComponent<RectTransform>());
                backdrop = bg.AddComponent<Image>();
                backdrop.color = backdropColor;
                backdrop.raycastTarget = false;
            }
            else backdrop = bgT.GetComponent<Image>();

            // 16:9 영상 표시 영역
            if (videoImage == null)
            {
                Transform vt = overlayRoot.transform.Find("VideoImage");
                if (vt != null) videoImage = vt.GetComponent<RawImage>();
                if (videoImage == null)
                {
                    GameObject vgo = new GameObject("VideoImage", typeof(RectTransform));
                    vgo.transform.SetParent(overlayRoot.transform, false);
                    videoImage = vgo.AddComponent<RawImage>();
                }
            }
            videoImage.raycastTarget = false;
            videoImage.color = Color.white;

            // fallback 캐릭터 이미지
            if (fallbackImage == null)
            {
                Transform ft = overlayRoot.transform.Find("FallbackImage");
                if (ft != null) fallbackImage = ft.GetComponent<RawImage>();
                if (fallbackImage == null)
                {
                    GameObject fgo = new GameObject("FallbackImage", typeof(RectTransform));
                    fgo.transform.SetParent(overlayRoot.transform, false);
                    fallbackImage = fgo.AddComponent<RawImage>();
                    fallbackImage.raycastTarget = false;
                }
            }
            fallbackImage.raycastTarget = false;

            // 강조 바
            if (accentBar == null)
            {
                Transform at = overlayRoot.transform.Find("AccentBar");
                if (at != null) accentBar = at.GetComponent<Image>();
                if (accentBar == null)
                {
                    GameObject ago = new GameObject("AccentBar", typeof(RectTransform));
                    ago.transform.SetParent(overlayRoot.transform, false);
                    accentBar = ago.AddComponent<Image>();
                    accentBar.raycastTarget = false;
                }
            }

            Font font = UiFont.Get();
            titleText = EnsureText(titleText, "TitleText", overlayRoot.transform, font, 72, TextAnchor.MiddleCenter, Color.white);
            nameText = EnsureText(nameText, "NameText", overlayRoot.transform, font, 40, TextAnchor.MiddleCenter, new Color(1f, 0.9f, 0.55f, 1f));
            hintText = EnsureText(hintText, "HintText", overlayRoot.transform, font, 24, TextAnchor.MiddleRight, new Color(1f, 1f, 1f, 0.75f));
            hintText.text = "Space · 클릭 → 건너뛰기";

            // 건너뛰기 버튼 (우측 상단)
            if (skipButton == null)
            {
                Transform bt = overlayRoot.transform.Find("SkipButton");
                if (bt != null) skipButton = bt.GetComponent<Button>();
                if (skipButton == null)
                {
                    GameObject bgo = new GameObject("SkipButton", typeof(RectTransform));
                    bgo.transform.SetParent(overlayRoot.transform, false);
                    Image bimg = bgo.AddComponent<Image>();
                    bimg.color = new Color(0f, 0f, 0f, 0.62f);
                    skipButton = bgo.AddComponent<Button>();
                    skipButton.targetGraphic = bimg;
                }
                RectTransform brt = skipButton.GetComponent<RectTransform>();
                brt.anchorMin = new Vector2(1f, 1f);
                brt.anchorMax = new Vector2(1f, 1f);
                brt.pivot = new Vector2(1f, 1f);
                brt.anchoredPosition = new Vector2(-36f, -30f);
                brt.sizeDelta = new Vector2(240f, 68f);
                skipButtonText = EnsureText(skipButtonText, "Label", skipButton.transform, font, 30, TextAnchor.MiddleCenter, Color.white);
                skipButtonText.text = "건너뛰기  ▶▶";
                Stretch(skipButtonText.rectTransform);
                skipButton.onClick.RemoveAllListeners();
                skipButton.onClick.AddListener(Skip);
            }

            overlayRoot.SetActive(false);
        }

        private static void Stretch(RectTransform rt)
        {
            rt.anchorMin = Vector2.zero;
            rt.anchorMax = Vector2.one;
            rt.offsetMin = Vector2.zero;
            rt.offsetMax = Vector2.zero;
        }

        private static Text EnsureText(Text existing, string name, Transform parent, Font font, int size, TextAnchor anchor, Color color)
        {
            Text t = existing;
            if (t == null)
            {
                Transform ct = parent.Find(name);
                if (ct != null) t = ct.GetComponent<Text>();
                if (t == null)
                {
                    GameObject go = new GameObject(name, typeof(RectTransform));
                    go.transform.SetParent(parent, false);
                    t = go.AddComponent<Text>();
                }
            }
            t.font = font;
            t.fontSize = size;
            t.alignment = anchor;
            t.color = color;
            t.fontStyle = FontStyle.Bold;
            t.raycastTarget = false;
            t.horizontalOverflow = HorizontalWrapMode.Overflow;
            t.verticalOverflow = VerticalWrapMode.Overflow;
            t.name = name;
            return t;
        }

        public void EnsureVideo()
        {
            if (videoPlayer == null)
            {
                videoPlayer = GetComponent<VideoPlayer>();
                if (videoPlayer == null) videoPlayer = gameObject.AddComponent<VideoPlayer>();
            }
            videoPlayer.playOnAwake = false;
            videoPlayer.isLooping = false;
            videoPlayer.waitForFirstFrame = true;
            videoPlayer.skipOnDrop = true;
            videoPlayer.source = VideoSource.Url;
            videoPlayer.renderMode = VideoRenderMode.RenderTexture;
            videoPlayer.aspectRatio = VideoAspectRatio.FitVertically;
            videoPlayer.audioOutputMode = VideoAudioOutputMode.AudioSource;
            videoPlayer.controlledAudioTrackCount = 1;
            videoPlayer.EnableAudioTrack(0, true);
            if (cutsceneSource == null)
            {
                cutsceneSource = GetComponent<AudioSource>();
                if (cutsceneSource == null)
                {
                    Transform t = transform.Find(BroadcastAudioManager.NameCutscene);
                    if (t != null) cutsceneSource = t.GetComponent<AudioSource>();
                }
            }
            if (cutsceneSource != null)
            {
                videoPlayer.SetTargetAudioSource(0, cutsceneSource);
            }
            if (videoRenderTexture == null)
            {
                videoRenderTexture = new RenderTexture(960, 540, 0, RenderTextureFormat.ARGB32);
                videoRenderTexture.name = "HeyLoserCutsceneRT";
                videoRenderTexture.filterMode = FilterMode.Bilinear;
                videoRenderTexture.Create();
            }
            videoPlayer.targetTexture = videoRenderTexture;
            if (videoImage != null) videoImage.texture = videoRenderTexture;
        }

        private void OnEnable()
        {
            if (videoPlayer == null) return;
            videoPlayer.loopPointReached += HandleLoopPointReached;
            videoPlayer.errorReceived += HandleError;
        }

        private void OnDisable()
        {
            if (videoPlayer == null) return;
            videoPlayer.loopPointReached -= HandleLoopPointReached;
            videoPlayer.errorReceived -= HandleError;
        }

        // ─────────────────────────────────────────────────────────────
        //  재생 시작
        // ─────────────────────────────────────────────────────────────
        public static string StreamingCutscenePath(string key)
        {
            return Path.Combine(Path.Combine(Application.streamingAssetsPath, "Cutscenes"), key + ".mp4");
        }

        /// <summary>컷신 재생 시작. onDone 은 완료·스킵·실패·타임아웃 어느 경우에도 정확히 1번 호출된다.</summary>
        public void Play(string cutsceneKey, string skillTitle, string characterName, Texture fallbackTexture, Color accent, Action onDone)
        {
            EnsureUi();
            EnsureVideo();

            if (IsPlaying) Finish();   // 안전장치: 이전 컷신이 남아 있으면 정리

            _currentKey = cutsceneKey;
            _onFinished = onDone;
            _elapsed = 0f;
            _videoReady = false;
            _videoStarted = false;
            _usingFallback = false;
            _finishing = false;
            _loopReached = false;
            IsPlaying = true;

            // 텍스트/색
            if (titleText != null) { titleText.text = string.IsNullOrEmpty(skillTitle) ? "필살기!!" : skillTitle + "!!"; titleText.color = new Color(1f, 0.96f, 0.78f, 1f); }
            if (nameText != null) nameText.text = characterName ?? "";
            Color ac = accent.a > 0.01f ? accent : defaultAccent;
            if (accentBar != null) accentBar.color = ac;
            if (skipButtonText != null) skipButtonText.color = Color.white;
            if (overlayGroup != null) { overlayGroup.alpha = 0f; overlayGroup.blocksRaycasts = true; }

            if (videoImage != null) videoImage.enabled = true;
            if (fallbackImage != null)
            {
                fallbackImage.enabled = false;
                fallbackImage.texture = fallbackTexture;
            }
            if (hintText != null) hintText.enabled = true;

            overlayRoot.SetActive(true);

            if (_routine != null) StopCoroutine(_routine);
            _routine = StartCoroutine(PlayRoutine(cutsceneKey));
        }

        private IEnumerator PlayRoutine(string key)
        {
            string url = null;
            bool needsCopy = Application.platform == RuntimePlatform.Android;
            if (needsCopy)
            {
                string dst = Path.Combine(Path.Combine(Application.persistentDataPath, "Cutscenes"), key + ".mp4");
                if (File.Exists(dst))
                {
                    url = dst;
                }
                else
                {
                    string src = Path.Combine(Path.Combine(Application.streamingAssetsPath, "Cutscenes"), key + ".mp4");
                    Directory.CreateDirectory(Path.GetDirectoryName(dst));
                    using (UnityWebRequest req = new UnityWebRequest(src))
                    {
                        req.downloadHandler = new DownloadHandlerFile(dst);
                        yield return req.SendWebRequest();
                        bool ok = req.result == UnityWebRequest.Result.Success;
                        if (ok && File.Exists(dst)) url = dst;
                    }
                }
            }
            else
            {
                string path = StreamingCutscenePath(key);
                if (File.Exists(path)) url = path;
            }

            if (string.IsNullOrEmpty(url))
            {
                ShowFallback();
                yield break;
            }

            // 준비(Prefetch) — prepareTimeout 안에 준비되면 재생, 아니면 fallback
            videoPlayer.Stop();
            videoPlayer.url = url;
            videoPlayer.Prepare();
            float wait = 0f;
            while (!videoPlayer.isPrepared && wait < prepareTimeout)
            {
                wait += Time.unscaledDeltaTime;
                yield return null;
            }
            if (!videoPlayer.isPrepared)
            {
                ShowFallback();
                yield break;
            }

            _videoReady = true;
            if (videoImage != null) videoImage.enabled = true;
            videoPlayer.Play();
            _videoStarted = true;

            // 실제로 재생이 시작됐는지 잠깐 확인 (코덱 문제로 조용히 멈추는 경우 대비)
            float check = 0f;
            while (check < 0.35f && !videoPlayer.isPlaying)
            {
                check += Time.unscaledDeltaTime;
                yield return null;
            }
            if (!videoPlayer.isPlaying && !_loopReached && _elapsed < maxSeconds - 0.1f)
            {
                ShowFallback();
            }
        }

        private void ShowFallback()
        {
            _usingFallback = true;
            if (videoPlayer != null) videoPlayer.Stop();
            if (videoImage != null) videoImage.enabled = false;
            if (fallbackImage != null)
            {
                fallbackImage.enabled = true;
                fallbackImage.color = Color.white;
            }
        }

        private void HandleLoopPointReached(VideoPlayer vp)
        {
            _loopReached = true;
            Finish();
        }

        private void HandleError(VideoPlayer vp, string message)
        {
            Debug.LogWarning("[CutsceneOverlay] VideoPlayer 오류 → fallback: " + message);
            ShowFallback();
            _elapsed = Mathf.Max(_elapsed, maxSeconds - fallbackHoldSeconds);
        }

        // ─────────────────────────────────────────────────────────────
        //  업데이트 (레이아웃 + 타임아웃 + 스킵 입력)
        // ─────────────────────────────────────────────────────────────
        private void Update()
        {
            if (!IsPlaying) return;
            float dt = Time.unscaledDeltaTime;
            _elapsed += dt;

            // 페이드 인
            if (overlayGroup != null)
            {
                overlayGroup.alpha = Mathf.MoveTowards(overlayGroup.alpha, 1f, dt * 8f);
            }

            LayoutOverlay();

            // 스킵 입력 (Space / Enter / Esc / 클릭)
            if (Input.GetKeyDown(KeyCode.Space) || Input.GetKeyDown(KeyCode.Return) || Input.GetKeyDown(KeyCode.Escape)
                || Input.GetMouseButtonDown(0))
            {
                Skip();
                return;
            }

            // 안전 타임아웃
            if (_elapsed >= maxSeconds)
            {
                Finish();
                return;
            }

            // fallback 카드 최소 유지 시간 후 종료
            if (_usingFallback && _elapsed >= Mathf.Min(fallbackHoldSeconds, maxSeconds - 0.05f))
            {
                Finish();
                return;
            }

            // 영상 재생이 확인된 뒤 조용히 멈춘 경우(loopPointReached 이벤트가 안 온 경우) 대비
            if (_videoStarted && _videoReady && !_usingFallback)
            {
                _lastVideoCheck += dt;
                if (_lastVideoCheck > 0.2f)
                {
                    _lastVideoCheck = 0f;
                    if (!videoPlayer.isPlaying && !_loopReached && _elapsed > 0.5f)
                    {
                        if (videoPlayer.time >= videoPlayer.length - 0.05 && videoPlayer.length > 0.05)
                        {
                            _loopReached = true;
                            Finish();
                        }
                    }
                }
            }
        }

        private void LayoutOverlay()
        {
            if (videoImage == null) return;
            float sw = Screen.width;
            float sh = Screen.height;
            if (sw <= 1f || sh <= 1f) return;
            if (overlayCanvas != null && overlayCanvas.renderMode != RenderMode.ScreenSpaceOverlay)
            {
                Rect r = overlayCanvas.GetComponent<RectTransform>().rect;
                sw = r.width;
                sh = r.height;
            }
            float h = sh * 0.94f;
            float w = h * 16f / 9f;
            float maxW = sw * 0.97f;
            if (w > maxW) { w = maxW; h = w * 9f / 16f; }

            RectTransform vrt = videoImage.rectTransform;
            vrt.anchorMin = new Vector2(0.5f, 0.5f);
            vrt.anchorMax = new Vector2(0.5f, 0.5f);
            vrt.pivot = new Vector2(0.5f, 0.5f);
            vrt.anchoredPosition = Vector2.zero;
            vrt.sizeDelta = new Vector2(w, h);

            // fallback 캐릭터 카드: 화면 높이의 72% 정사각
            if (fallbackImage != null)
            {
                float fs = sh * 0.72f;
                RectTransform frt = fallbackImage.rectTransform;
                frt.anchorMin = new Vector2(0.5f, 0.5f);
                frt.anchorMax = new Vector2(0.5f, 0.5f);
                frt.pivot = new Vector2(0.5f, 0.5f);
                frt.anchoredPosition = new Vector2(0f, -10f);
                frt.sizeDelta = new Vector2(fs, fs);
            }
            // 타이틀: 영상 위/아래 여백(화면 상단 12%)에 배치
            if (titleText != null)
            {
                RectTransform trt = titleText.rectTransform;
                trt.anchorMin = new Vector2(0.5f, 1f);
                trt.anchorMax = new Vector2(0.5f, 1f);
                trt.pivot = new Vector2(0.5f, 1f);
                trt.anchoredPosition = new Vector2(0f, -sh * 0.035f);
                trt.sizeDelta = new Vector2(sw, 110f);
                titleText.fontSize = Mathf.RoundToInt(Mathf.Clamp(sh * 0.065f, 28f, 96f));
            }
            if (nameText != null)
            {
                RectTransform nrt = nameText.rectTransform;
                nrt.anchorMin = new Vector2(0.5f, 0f);
                nrt.anchorMax = new Vector2(0.5f, 0f);
                nrt.pivot = new Vector2(0.5f, 0f);
                nrt.anchoredPosition = new Vector2(0f, sh * 0.012f);
                nrt.sizeDelta = new Vector2(sw, 64f);
                nameText.fontSize = Mathf.RoundToInt(Mathf.Clamp(sh * 0.038f, 20f, 54f));
            }
            if (accentBar != null)
            {
                RectTransform art = accentBar.rectTransform;
                art.anchorMin = new Vector2(0.5f, 0f);
                art.anchorMax = new Vector2(0.5f, 0f);
                art.pivot = new Vector2(0.5f, 0f);
                art.anchoredPosition = new Vector2(0f, sh * 0.088f);
                art.sizeDelta = new Vector2(Mathf.Min(sw * 0.42f, 760f), 8f);
            }
            if (hintText != null)
            {
                RectTransform hrt = hintText.rectTransform;
                hrt.anchorMin = new Vector2(1f, 0f);
                hrt.anchorMax = new Vector2(1f, 0f);
                hrt.pivot = new Vector2(1f, 0f);
                hrt.anchoredPosition = new Vector2(-40f, 24f);
                hrt.sizeDelta = new Vector2(520f, 40f);
                hintText.fontSize = Mathf.RoundToInt(Mathf.Clamp(sh * 0.024f, 16f, 32f));
            }
        }

        public void Skip()
        {
            Finish();
        }

        /// <summary>즉시 정리 (레이스 재시작 등)</summary>
        public void HideImmediate()
        {
            if (videoPlayer != null) { try { videoPlayer.Stop(); } catch (Exception) { } }
            if (overlayRoot != null) overlayRoot.SetActive(false);
            IsPlaying = false;
            _onFinished = null;
            if (_routine != null) { StopCoroutine(_routine); _routine = null; }
        }

        private void Finish()
        {
            if (_finishing) return;
            _finishing = true;
            IsPlaying = false;
            if (_routine != null) { StopCoroutine(_routine); _routine = null; }
            if (videoPlayer != null) { try { videoPlayer.Stop(); } catch (Exception) { } }
            if (overlayRoot != null) overlayRoot.SetActive(false);
            if (cutsceneSource != null) cutsceneSource.Stop();

            Action cb = _onFinished;
            _onFinished = null;
            string key = _currentKey;
            // onDone 안에서 같은 프레임에 다시 Play() 가 호출될 수 있으므로 콜백을 마지막에 호출
            if (cb != null) cb();
            if (OnCutsceneFinished != null) OnCutsceneFinished(key);
            _finishing = false;
        }
    }

    /// <summary>런타임 UI 공용 폰트 (한글 지원 OS 폰트 우선, 없으면 유니티 기본 폰트)</summary>
    public static class UiFont
    {
        private static Font _cached;

        public static Font Get()
        {
            if (_cached != null) return _cached;
            try
            {
                _cached = Font.CreateDynamicFontFromOSFont(new string[]
                {
                    "Malgun Gothic", "맑은 고딕", "Apple SD Gothic Neo", "Noto Sans CJK KR", "Noto Sans KR",
                    "NanumGothic", "Arial Unicode MS", "Arial"
                }, 32);
            }
            catch (Exception) { _cached = null; }
            if (_cached == null)
            {
                try { _cached = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf"); } catch (Exception) { _cached = null; }
            }
            return _cached;
        }
    }
}
