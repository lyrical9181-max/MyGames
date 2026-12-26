#if UNITY_EDITOR
using System;
using System.Collections.Generic;
using System.IO;
using HeyLoser.EditorTools;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;

namespace HeyLoser.Editor
{
    /// <summary>
    /// 헤드리스(무인) Android APK 빌드 진입점.
    ///
    ///   · GitHub Actions(GameCI unity-builder@v4) : buildMethod = HeyLoser.Editor.HeyLoserBuildCLI.BuildAndroid
    ///   · 로컬 에디터 메뉴                          : HeyLoser ▶ Android APK 빌드
    ///
    /// 동작 순서:
    ///   1) HeyLoserSceneSetup.SetupSceneInternal() 로 Assets/Scenes/HeyLoserRace.unity 생성·저장 + Build Settings 등록 (대화상자 없음)
    ///   2) Build Target 을 Android 로 전환
    ///   3) Android 플레이어 설정(패키지명·버전·아키텍처·IL2CPP) 적용
    ///   4) build/Android/hey_loser_3d.apk 로 빌드 (Unity 프로젝트 루트 = 저장소의 unity3d/ 기준)
    ///   5) 배치모드에서는 EditorApplication.Exit(성공 0 / 실패 1) 로 종료
    /// </summary>
    public static class HeyLoserBuildCLI
    {
        /// <summary>Unity 프로젝트 루트(unity3d/) 기준 APK 출력 폴더.</summary>
        public const string BuildDirectory = "build/Android";
        /// <summary>출력 APK 파일 이름.</summary>
        public const string ApkFileName = "hey_loser_3d.apk";
        /// <summary>안드로이드 앱 패키지 ID.</summary>
        public const string AndroidApplicationId = "com.heyloser.rac3d";

        [MenuItem("HeyLoser/Android APK 빌드", false, 40)]
        public static void BuildFromMenu()
        {
            BuildAndroid();
        }

        /// <summary>
        /// 빌드 진입점 (GameCI unity-builder 의 -executeMethod 로 호출된다).
        /// 성공 시 exit code 0, 실패 시 1.
        /// </summary>
        public static void BuildAndroid()
        {
            bool batch = Application.isBatchMode;
            int exitCode = 1;
            try
            {
                exitCode = RunBuild();
            }
            catch (Exception e)
            {
                Debug.LogError("[HeyLoser] Android 빌드 중 예외 발생: " + e);
                exitCode = 1;
            }

            if (exitCode == 0)
                Debug.Log("[HeyLoser] Android 빌드 성공 (exit 0)");
            else
                Debug.LogError("[HeyLoser] Android 빌드 실패 (exit " + exitCode + ")");

            if (batch)
            {
                // CI(GameCI) 배치모드: 프로세스 종료 코드로 성공/실패를 전달한다.
                EditorApplication.Exit(exitCode);
            }
            else if (exitCode != 0)
            {
                EditorUtility.DisplayDialog("HeyLoser — Android 빌드 실패",
                    "Console 창의 [HeyLoser] 로그를 확인하세요.", "확인");
            }
        }

        private static int RunBuild()
        {
            Debug.Log("[HeyLoser] ===== Android APK 빌드 시작 (Unity " + Application.unityVersion +
                      ", batchMode=" + Application.isBatchMode + ") =====");

            // ── 1) 레이스 씬 생성·저장 + Build Settings 등록 (대화상자 없이) ──
            bool saved = HeyLoserSceneSetup.SetupSceneInternal();
            if (!saved || !File.Exists(ProjectPath(HeyLoserSceneSetup.ScenePath)))
            {
                Debug.LogError("[HeyLoser] 레이스 씬 생성/저장 실패: " + HeyLoserSceneSetup.ScenePath);
                return 1;
            }

            // ── 2) Android 빌드 타깃으로 전환 ──
            if (EditorUserBuildSettings.activeBuildTarget != BuildTarget.Android)
            {
                Debug.Log("[HeyLoser] 빌드 타깃 전환: " + EditorUserBuildSettings.activeBuildTarget + " → Android");
                if (!EditorUserBuildSettings.SwitchActiveBuildTarget(BuildTargetGroup.Android, BuildTarget.Android))
                {
                    Debug.LogError("[HeyLoser] Android 빌드 타깃 전환 실패 — 에디터에 Android Build Support 모듈이 설치돼 있는지 확인하세요.");
                    return 1;
                }
            }

            // ── 3) Android 플레이어 설정 ──
            ApplyAndroidPlayerSettings();

            // ── 4) 빌드할 씬 목록 (Build Settings 에 등록된 씬, 최소한 레이스 씬은 포함) ──
            string[] scenes = EnabledScenePaths();
            if (scenes.Length == 0 || Array.IndexOf(scenes, HeyLoserSceneSetup.ScenePath) < 0)
                scenes = new[] { HeyLoserSceneSetup.ScenePath };
            Debug.Log("[HeyLoser] 빌드 씬(" + scenes.Length + "): " + string.Join(", ", scenes));

            // ── 5) APK 출력 경로: <프로젝트 루트>/build/Android/hey_loser_3d.apk ──
            //      (Unity 프로세스의 현재 폴더에 상관없이 항상 프로젝트 폴더 기준으로 잡는다)
            string outputDir = ProjectPath(BuildDirectory);
            Directory.CreateDirectory(outputDir);
            string apkPath = Path.Combine(outputDir, ApkFileName);
            if (File.Exists(apkPath)) File.Delete(apkPath);
            Debug.Log("[HeyLoser] APK 출력 경로: " + apkPath);

            // ── 6) 빌드 실행 ──
            BuildPlayerOptions options = new BuildPlayerOptions
            {
                scenes = scenes,
                locationPathName = apkPath,
                target = BuildTarget.Android,
                targetGroup = BuildTargetGroup.Android,
                options = BuildOptions.None,
            };

            BuildReport report = BuildPipeline.BuildPlayer(options);
            BuildSummary summary = report.summary;
            Debug.Log("[HeyLoser] BuildResult=" + summary.result +
                      " · errors=" + summary.totalErrors +
                      " · warnings=" + summary.totalWarnings +
                      " · size=" + summary.totalSize + " bytes" +
                      " · time=" + summary.totalTime);

            if (summary.result != BuildResult.Succeeded || summary.totalErrors > 0)
            {
                Debug.LogError("[HeyLoser] Android 빌드 실패: " + summary.result + " (errors=" + summary.totalErrors + ")");
                return 1;
            }

            if (!File.Exists(apkPath) || new FileInfo(apkPath).Length == 0)
            {
                Debug.LogError("[HeyLoser] 빌드는 성공했지만 APK 파일이 없습니다: " + apkPath);
                return 1;
            }

            Debug.Log("[HeyLoser] APK 생성 완료: " + apkPath + " (" + new FileInfo(apkPath).Length + " bytes)");
            return 0;
        }

        /// <summary>무인 빌드에 필요한 Android 플레이어 설정을 매번 동일하게 적용한다.</summary>
        private static void ApplyAndroidPlayerSettings()
        {
            // 회사명(HeyLoser Studio) · 제품명(HeyLoser) · 가로 고정
            HeyLoserSceneSetup.ApplyPlayerSettings();

            PlayerSettings.SetApplicationIdentifier(NamedBuildTarget.Android, AndroidApplicationId);
            PlayerSettings.bundleVersion = "1.0.0";
            PlayerSettings.Android.bundleVersionCode = 1;

            // Android 7.0(Nougat) 이상에서 설치 가능
            PlayerSettings.Android.minSdkVersion = AndroidSdkVersions.AndroidApiLevel24;
            PlayerSettings.Android.targetSdkVersion = AndroidSdkVersions.AndroidApiLevelAuto;

            // IL2CPP + ARMv7/ARM64: 32비트 전용 폰과 64비트 전용 폰(Pixel 7+, Galaxy S24 등) 모두 설치 가능
            PlayerSettings.SetScriptingBackend(NamedBuildTarget.Android, ScriptingImplementation.IL2CPP);
            PlayerSettings.Android.targetArchitectures = AndroidArchitecture.ARMv7 | AndroidArchitecture.ARM64;

            // .aab(스토어용) 대신 .apk 로 출력
            EditorUserBuildSettings.buildAppBundle = false;

            Debug.Log("[HeyLoser] Android 설정 — id=" + AndroidApplicationId +
                      ", version=1.0.0(1), minSdk=24, backend=IL2CPP, arch=ARMv7|ARM64, apk=true");
        }

        /// <summary>Unity 프로젝트 루트(Assets 폴더의 부모 = 저장소의 unity3d/) 기준 절대 경로.</summary>
        private static string ProjectPath(string relativePath)
        {
            string root = Path.GetFullPath(Path.Combine(Application.dataPath, ".."));
            return Path.GetFullPath(Path.Combine(root, relativePath));
        }

        private static string[] EnabledScenePaths()
        {
            List<string> list = new List<string>();
            EditorBuildSettingsScene[] registered = EditorBuildSettings.scenes;
            if (registered != null)
            {
                for (int i = 0; i < registered.Length; i++)
                {
                    if (registered[i] != null && registered[i].enabled && !string.IsNullOrEmpty(registered[i].path))
                        list.Add(registered[i].path);
                }
            }
            return list.ToArray();
        }
    }
}
#endif
