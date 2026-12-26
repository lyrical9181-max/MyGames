#if UNITY_EDITOR
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.SceneManagement;
using UnityEngine.UI;
using UnityEngine.Video;
using HeyLoser;

namespace HeyLoser.EditorTools
{
    /// <summary>
    /// 상단 메뉴 [HeyLoser] → 원클릭 씬 빌더.
    ///
    ///   HeyLoser ▶ Setup 3D Race Scene     : 새 씬에 필요한 GameObject·컴포넌트·AudioSource 5채널·VideoPlayer·Canvas·
    ///                                         주자 8명·카메라를 전부 자동 조립하고 에셋(누끼 PNG 8 · 해설 mp3 11 · SFX 5)을 연결한 뒤
    ///                                         Assets/Scenes/HeyLoserRace.unity 로 저장 + Build Settings 등록.
    ///   HeyLoser ▶ Open Race Scene         : 저장된 레이스 씬 열기
    ///   HeyLoser ▶ Validate Assets         : 에셋 누락 점검 (콘솔에 목록 출력)
    ///
    /// 씬을 저장한 뒤 상단 ▶ Play 버튼만 누르면 3D 경기장이 생성되고 레이스가 시작됩니다.
    /// </summary>
    public static class HeyLoserSceneSetup
    {
        public const string ScenePath = "Assets/Scenes/HeyLoserRace.unity";
        private const string CharDir = "Assets/HeyLoser/Art/Characters/";
        private const string CommentaryDir = "Assets/HeyLoser/Audio/Commentary/";
        private const string SfxDir = "Assets/HeyLoser/Audio/SFX/";
        private const string GeneratedDir = "Assets/HeyLoser/Generated/";

        [MenuItem("HeyLoser/Setup 3D Race Scene", false, 0)]
        public static void SetupScene()
        {
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;

            bool saved = SetupSceneInternal();

            EditorUtility.DisplayDialog("HeyLoser — 3D 레이스 씬 준비 완료!",
                (saved ? "씬 저장: " + ScenePath + "\n\n" : "씬 저장에 실패했습니다.\n\n") +
                "이제 상단 ▶ Play 버튼을 누르세요!\n\n" +
                "· 3D 경기장(관중석·관중·펜스·결승 아치·전광판)이 자동 생성됩니다\n" +
                "· 카운트다운 → 출발 → 필살기 컷신+폭풍 가속+해설 → 결과 화면\n" +
                "· Space = 컷신 건너뛰기 / 결과에서 다시하기, R = 레이스 재시작, M = 소리 토글",
                "확인");
        }

        /// <summary>
        /// 대화상자 · 사용자 확인 없이 레이스 씬을 생성·저장하고 Build Settings에 등록한다.
        /// 배치모드(CI) 빌드 스크립트 <see cref="HeyLoser.Editor.HeyLoserBuildCLI"/> 에서 호출한다.
        /// 반환값: 씬 저장 성공 여부.
        /// </summary>
        public static bool SetupSceneInternal()
        {
            ConfigureTextureImporters();
            ApplyPlayerSettings();
            EnsureFolder("Assets/Scenes");
            EnsureFolder(GeneratedDir.TrimEnd('/'));

            Scene scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            // ── 1) 루트: HeyLoserGame (RaceGameManager + RaceEngine + BroadcastAudioManager) ──
            GameObject root = new GameObject("HeyLoserGame");
            RaceGameManager gm = root.AddComponent<RaceGameManager>();
            RaceEngine engine = root.AddComponent<RaceEngine>();
            BroadcastAudioManager audioMgr = root.AddComponent<BroadcastAudioManager>();

            // ── 2) 5채널 독립 AudioSource ─────────────────────────
            audioMgr.commentarySource = CreateAudioChannel(root, BroadcastAudioManager.NameCommentary, 0, false);
            audioMgr.cutsceneSource = CreateAudioChannel(root, BroadcastAudioManager.NameCutscene, 32, false);
            audioMgr.hoofStepLoop = CreateAudioChannel(root, BroadcastAudioManager.NameHoof, 128, true);
            audioMgr.crowdCheerLoop = CreateAudioChannel(root, BroadcastAudioManager.NameCrowd, 160, true);
            audioMgr.sfxSource = CreateAudioChannel(root, BroadcastAudioManager.NameSfx, 64, false);
            audioMgr.cutsceneSource.volume = audioMgr.cutsceneVolume;

            // ── 3) 클립 연결 ───────────────────────────────────────
            List<AudioClip> commentary = new List<AudioClip>();
            for (int i = 0; i < RacerCatalog.CommentaryKeys.Length; i++)
            {
                string key = RacerCatalog.CommentaryKeys[i];
                AudioClip clip = AssetDatabase.LoadAssetAtPath<AudioClip>(CommentaryDir + key + ".mp3");
                if (clip != null) commentary.Add(clip);
                else Debug.LogWarning("[HeyLoser] 해설 mp3 누락: " + key);
            }
            audioMgr.commentaryClips = commentary.ToArray();
            audioMgr.hoofLoopClip = AssetDatabase.LoadAssetAtPath<AudioClip>(SfxDir + "hoof_loop.wav");
            audioMgr.crowdLoopClip = AssetDatabase.LoadAssetAtPath<AudioClip>(SfxDir + "crowd_loop.wav");
            audioMgr.startBellClip = AssetDatabase.LoadAssetAtPath<AudioClip>(SfxDir + "start_bell.wav");
            audioMgr.ultBoomClip = AssetDatabase.LoadAssetAtPath<AudioClip>(SfxDir + "ult_boom.wav");
            audioMgr.finishFanfareClip = AssetDatabase.LoadAssetAtPath<AudioClip>(SfxDir + "finish_fanfare.wav");

            // ── 4) 경기장 ─────────────────────────────────────────
            GameObject trackGo = new GameObject("Track");
            trackGo.transform.SetParent(root.transform, false);
            RaceTrackBuilder track = trackGo.AddComponent<RaceTrackBuilder>();

            // ── 5) 카메라 ─────────────────────────────────────────
            GameObject camGo = new GameObject("Main Camera");
            camGo.tag = "MainCamera";
            camGo.transform.position = new Vector3(-46f, 21f, -46f);
            camGo.transform.rotation = Quaternion.LookRotation(new Vector3(0f, 5f, 26f) - camGo.transform.position, Vector3.up);
            Camera cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = track.skyColor;
            cam.fieldOfView = 44f;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 2600f;
            camGo.AddComponent<AudioListener>();
            RaceCameraController camCtrl = camGo.AddComponent<RaceCameraController>();
            camCtrl.cam = cam;
            camCtrl.engine = engine;
            camCtrl.track = track;

            // 씬 뷰 미리보기용 태양 (실행 시 RaceTrackBuilder 가 이 방향광을 그대로 재사용한다)
            GameObject sunGo = new GameObject("Sun");
            Light sun = sunGo.AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.color = track.sunColor;
            sun.intensity = 1.15f;
            sun.shadows = LightShadows.None;
            sunGo.transform.rotation = Quaternion.Euler(52f, -28f, 0f);

            // ── 6) 주자 8명 ───────────────────────────────────────
            GameObject racersRoot = new GameObject("Racers");
            racersRoot.transform.SetParent(root.transform, false);
            RacerVisualController[] racerArr = new RacerVisualController[RacerCatalog.Count];
            Texture2D[] charTextures = new Texture2D[RacerCatalog.Count];
            Transform[] racerRoots = new Transform[RacerCatalog.Count];
            for (int i = 0; i < RacerCatalog.Count; i++)
            {
                RacerData data = RacerCatalog.ByIndex(i);
                GameObject rgo = new GameObject("Racer_" + (i + 1) + "_" + data.id);
                rgo.transform.SetParent(racersRoot.transform, false);
                rgo.transform.localPosition = new Vector3(track.LaneX(i), 0f, 0f);
                RacerVisualController rvc = rgo.AddComponent<RacerVisualController>();
                rvc.racerIndex = i;
                rvc.characterTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(CharDir + data.id + "_cutout.png");
                if (rvc.characterTexture == null) rvc.characterTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(CharDir + data.id + ".png");
                rvc.cameraTransform = camGo.transform;
                rvc.track = track;
                rvc.engine = engine;
                racerArr[i] = rvc;
                charTextures[i] = rvc.characterTexture;
                racerRoots[i] = rgo.transform;
            }
            camCtrl.racerRoots = racerRoots;
            track.cameraTransform = camGo.transform;

            // ── 7) HUD Canvas ─────────────────────────────────────
            GameObject hudGo = new GameObject("HUDCanvas", typeof(RectTransform));
            hudGo.transform.SetParent(root.transform, false);
            Canvas canvas = hudGo.AddComponent<Canvas>();
            canvas.renderMode = RenderMode.ScreenSpaceOverlay;
            canvas.sortingOrder = 100;
            CanvasScaler scaler = hudGo.AddComponent<CanvasScaler>();
            scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
            scaler.referenceResolution = new Vector2(1920f, 1080f);
            scaler.matchWidthOrHeight = 0.5f;
            hudGo.AddComponent<GraphicRaycaster>();
            HeyLoserHUD hud = hudGo.AddComponent<HeyLoserHUD>();
            hud.canvas = canvas;
            hud.engine = engine;
            hud.track = track;

            // ── 8) 컷신 오버레이 (VideoPlayer + 전용 AudioSource) ──
            GameObject cutGo = new GameObject("CutsceneOverlay");
            cutGo.transform.SetParent(root.transform, false);
            CutsceneOverlayController cut = cutGo.AddComponent<CutsceneOverlayController>();
            VideoPlayer vp = cutGo.AddComponent<VideoPlayer>();
            vp.playOnAwake = false;
            vp.isLooping = false;
            vp.source = VideoSource.Url;
            vp.renderMode = VideoRenderMode.RenderTexture;
            vp.audioOutputMode = VideoAudioOutputMode.AudioSource;
            vp.controlledAudioTrackCount = 1;
            cut.videoPlayer = vp;
            cut.cutsceneSource = audioMgr.cutsceneSource;

            // ── 9) EventSystem ────────────────────────────────────
            GameObject esGo = new GameObject("EventSystem");
            esGo.AddComponent<EventSystem>();
            esGo.AddComponent<StandaloneInputModule>();

            // ── 10) RaceGameManager 연결 ──────────────────────────
            gm.engine = engine;
            gm.audioManager = audioMgr;
            gm.cameraController = camCtrl;
            gm.mainCamera = cam;
            gm.audioListener = camGo.GetComponent<AudioListener>();
            gm.track = track;
            gm.hud = hud;
            gm.cutsceneOverlay = cut;
            gm.racers = racerArr;
            gm.characterTextures = charTextures;
            gm.commentaryClips = audioMgr.commentaryClips;
            gm.hoofLoopClip = audioMgr.hoofLoopClip;
            gm.crowdLoopClip = audioMgr.crowdLoopClip;
            gm.startBellClip = audioMgr.startBellClip;
            gm.ultBoomClip = audioMgr.ultBoomClip;
            gm.finishFanfareClip = audioMgr.finishFanfareClip;
            gm.warmupMaterials = CreateWarmupMaterials();
            engine.useFixedSeed = gm.useFixedSeed;
            engine.fixedSeed = gm.fixedSeed;

            // ── 11) 저장 + Build Settings 등록 ───────────────────
            EditorSceneManager.MarkSceneDirty(scene);
            bool saved = EditorSceneManager.SaveScene(scene, ScenePath);
            if (saved)
            {
                EditorBuildSettings.scenes = new EditorBuildSettingsScene[]
                {
                    new EditorBuildSettingsScene(ScenePath, true)
                };
                AssetDatabase.SaveAssets();
                AssetDatabase.Refresh();
            }

            Selection.activeGameObject = root;
            Debug.Log("[HeyLoser] SetupSceneInternal — 씬 " + (saved ? "저장 성공: " : "저장 실패: ") + ScenePath);
            return saved;
        }

        [MenuItem("HeyLoser/Open Race Scene", false, 1)]
        public static void OpenRaceScene()
        {
            if (!File.Exists(ScenePath))
            {
                EditorUtility.DisplayDialog("HeyLoser", "레이스 씬이 아직 없습니다.\n먼저 HeyLoser ▶ Setup 3D Race Scene 을 실행하세요.", "확인");
                return;
            }
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
        }

        [MenuItem("HeyLoser/Validate Assets", false, 20)]
        public static void ValidateAssets()
        {
            int missing = 0;
            for (int i = 0; i < RacerCatalog.Count; i++)
            {
                RacerData d = RacerCatalog.ByIndex(i);
                missing += Check(CharDir + d.id + ".png", "캐릭터 원본 PNG");
                missing += Check(CharDir + d.id + "_cutout.png", "캐릭터 누끼 PNG");
                missing += Check("Assets/StreamingAssets/Cutscenes/" + d.cutsceneKey + ".mp4", "필살기 컷신 mp4");
            }
            for (int i = 0; i < RacerCatalog.CommentaryKeys.Length; i++)
                missing += Check(CommentaryDir + RacerCatalog.CommentaryKeys[i] + ".mp3", "해설 mp3");
            string[] sfx = { "hoof_loop.wav", "crowd_loop.wav", "start_bell.wav", "ult_boom.wav", "finish_fanfare.wav" };
            for (int i = 0; i < sfx.Length; i++) missing += Check(SfxDir + sfx[i], "SFX");
            Debug.Log("[HeyLoser] 에셋 점검 완료 — 누락 " + missing + "개 / 필살기 배율 2.8~4.0x 범위: " + (RacerCatalog.SurgeMultipliersInRange() ? "OK" : "확인필요"));
            EditorUtility.DisplayDialog("HeyLoser — 에셋 점검", missing == 0 ? "모든 에셋이 정상입니다! (누락 0개)" : "누락 " + missing + "개 — Console 창을 확인하세요.", "확인");
        }

        /// <summary>가로 화면(레이스 방송)에 맞춘 기본 Player 설정을 잡아 둔다.</summary>
        public static void ApplyPlayerSettings()
        {
            try
            {
                PlayerSettings.companyName = "HeyLoser Studio";
                PlayerSettings.productName = "HeyLoser";
                PlayerSettings.defaultInterfaceOrientation = UIOrientation.LandscapeLeft;
                PlayerSettings.allowedAutorotateToLandscapeLeft = true;
                PlayerSettings.allowedAutorotateToLandscapeRight = true;
                PlayerSettings.allowedAutorotateToPortrait = false;
                PlayerSettings.allowedAutorotateToPortraitUpsideDown = false;
            }
            catch (System.Exception e)
            {
                Debug.LogWarning("[HeyLoser] PlayerSettings 적용은 건너뜀: " + e.Message);
            }
        }

        private static int Check(string assetPath, string label)
        {
            if (File.Exists(assetPath)) return 0;
            Debug.LogWarning("[HeyLoser] 누락(" + label + "): " + assetPath);
            return 1;
        }

        // ─────────────────────────────────────────────────────────
        //  헬퍼
        // ─────────────────────────────────────────────────────────
        private static AudioSource CreateAudioChannel(GameObject parent, string name, int priority, bool loop)
        {
            GameObject go = new GameObject(name);
            go.transform.SetParent(parent.transform, false);
            AudioSource src = go.AddComponent<AudioSource>();
            src.playOnAwake = false;
            src.loop = loop;
            src.spatialBlend = 0f;
            src.priority = priority;
            src.dopplerLevel = 0f;
            src.volume = 0f;
            return src;
        }

        private static void EnsureFolder(string folder)
        {
            if (AssetDatabase.IsValidFolder(folder)) return;
            string parent = Path.GetDirectoryName(folder).Replace('\\', '/');
            string leaf = Path.GetFileName(folder);
            if (!AssetDatabase.IsValidFolder(parent)) EnsureFolder(parent);
            AssetDatabase.CreateFolder(parent, leaf);
        }

        private static void ConfigureTextureImporters()
        {
            for (int i = 0; i < RacerCatalog.Count; i++)
            {
                RacerData d = RacerCatalog.ByIndex(i);
                ConfigurePng(CharDir + d.id + "_cutout.png", true);
                ConfigurePng(CharDir + d.id + ".png", false);
            }
        }

        private static void ConfigurePng(string path, bool cutout)
        {
            TextureImporter ti = AssetImporter.GetAtPath(path) as TextureImporter;
            if (ti == null) return;
            bool dirty = false;
            if (ti.textureType != TextureImporterType.Default) { ti.textureType = TextureImporterType.Default; dirty = true; }
            if (cutout && !ti.alphaIsTransparency) { ti.alphaIsTransparency = true; dirty = true; }
            if (ti.maxTextureSize != 1024) { ti.maxTextureSize = 1024; dirty = true; }
            if (ti.mipmapEnabled != true) { ti.mipmapEnabled = true; dirty = true; }
            if (ti.wrapMode != TextureWrapMode.Clamp) { ti.wrapMode = TextureWrapMode.Clamp; dirty = true; }
            if (ti.filterMode != FilterMode.Bilinear) { ti.filterMode = FilterMode.Bilinear; dirty = true; }
            if (dirty) ti.SaveAndReimport();
        }

        /// <summary>빌드에 Standard / Sprites-Default 셰이더가 반드시 포함되도록 머티리얼 에셋을 만들어 둔다.</summary>
        private static Material[] CreateWarmupMaterials()
        {
            List<Material> list = new List<Material>();
            Material lit = EnsureWarmupMaterial("HL_Standard_Warmup.mat", "Standard");
            Material unlit = EnsureWarmupMaterial("HL_Sprites_Warmup.mat", "Sprites/Default");
            if (lit != null) list.Add(lit);
            if (unlit != null) list.Add(unlit);

            // 가능하면 GraphicsSettings 의 Always Included Shaders 에도 추가
            try
            {
                Shader standard = Shader.Find("Standard");
                if (standard != null)
                {
                    Object gs = AssetDatabase.LoadAssetAtPath<Object>("ProjectSettings/GraphicsSettings.asset");
                    if (gs != null)
                    {
                        SerializedObject so = new SerializedObject(gs);
                        SerializedProperty arr = so.FindProperty("m_AlwaysIncludedShaders");
                        if (arr != null && arr.isArray)
                        {
                            bool found = false;
                            for (int i = 0; i < arr.arraySize; i++)
                            {
                                if (arr.GetArrayElementAtIndex(i).objectReferenceValue == standard) { found = true; break; }
                            }
                            if (!found)
                            {
                                arr.InsertArrayElementAtIndex(arr.arraySize);
                                arr.GetArrayElementAtIndex(arr.arraySize - 1).objectReferenceValue = standard;
                                so.ApplyModifiedProperties();
                            }
                        }
                    }
                }
            }
            catch (System.Exception e)
            {
                Debug.LogWarning("[HeyLoser] Always Included Shaders 등록은 건너뜀: " + e.Message);
            }
            return list.ToArray();
        }

        private static Material EnsureWarmupMaterial(string fileName, string shaderName)
        {
            string path = GeneratedDir + fileName;
            Material m = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (m != null) return m;
            Shader sh = Shader.Find(shaderName);
            if (sh == null) return null;
            m = new Material(sh);
            m.name = fileName.Replace(".mat", "");
            AssetDatabase.CreateAsset(m, path);
            return m;
        }
    }
}
#endif
