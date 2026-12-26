using System.Collections.Generic;
using UnityEngine;

namespace HeyLoser
{
    /// <summary>
    /// 방송국 5채널 독립 오디오 매니저 — "컷신 중 해설이 끊기는 문제"를 구조적으로 해결한다.
    ///
    ///   채널 1  CommentarySource  폭주 캐스터 + 무덤덤 해설 mp3 (priority 0 · 전용 AudioSource)
    ///                            → 어떤 코드도 컷신 때문에 이 소스를 pause/mute 하지 않는다.
    ///   채널 2  CutsceneSource    VideoPlayer.audioOutputMode = AudioSource 로 분리 라우팅 (volume 0.28)
    ///                            → 컷신 소리는 이 채널에서만 난다. 해설과 물리적으로 다른 AudioSource.
    ///   채널 3  HoofStepLoop      "두구두구" 발굽/발소리 루프 — 선두 속도에 연동해 피치/볼륨이 오른다.
    ///   채널 4  CrowdCheerLoop    관중 함성("와아아아!") 루프 — 결승선에 가까워질수록 볼륨·긴장도 상승.
    ///   채널 5  SfxSource         출발 벨/총성, 필살기 "쾅!", 결승 팡파르 (PlayOneShot).
    /// </summary>
    [DisallowMultipleComponent]
    public class BroadcastAudioManager : MonoBehaviour
    {
        public const string NameCommentary = "CommentarySource";
        public const string NameCutscene = "CutsceneSource";
        public const string NameHoof = "HoofStepLoop";
        public const string NameCrowd = "CrowdCheerLoop";
        public const string NameSfx = "SfxSource";

        [Header("채널 1 · 해설 (컷신 중 절대 끊지 않는다)")]
        public AudioSource commentarySource;
        [Header("채널 2 · 컷신 오디오 (VideoPlayer 전용 라우팅)")]
        public AudioSource cutsceneSource;
        [Header("채널 3 · 발굽 소리 루프")]
        public AudioSource hoofStepLoop;
        [Header("채널 4 · 관중 함성 루프")]
        public AudioSource crowdCheerLoop;
        [Header("채널 5 · 효과음 (출발/필살기/결승)")]
        public AudioSource sfxSource;

        [Header("클립 (에디터 셋업이 자동 연결)")]
        public AudioClip[] commentaryClips;
        public AudioClip hoofLoopClip;
        public AudioClip crowdLoopClip;
        public AudioClip startBellClip;
        public AudioClip ultBoomClip;
        public AudioClip finishFanfareClip;

        [Header("볼륨")]
        [Range(0f, 1f)] public float commentaryVolume = 1.0f;
        [Range(0f, 0.6f)] public float cutsceneVolume = 0.28f;
        [Range(0f, 1f)] public float hoofVolumeMax = 0.42f;
        [Range(0f, 1f)] public float crowdVolumeMax = 0.38f;
        [Range(0f, 1f)] public float sfxVolume = 0.9f;

        [Header("발굽 피치")]
        public float hoofPitchMin = 0.90f;
        public float hoofPitchMax = 1.55f;

        private readonly Dictionary<string, AudioClip> _clipByKey = new Dictionary<string, AudioClip>();
        private bool _loopsOn;
        private bool _muted;
        private float _commentaryDuck = 1f;

        public bool IsMuted { get { return _muted; } }
        public bool IsCommentaryPlaying { get { return commentarySource != null && commentarySource.isPlaying; } }

        private void Awake()
        {
            EnsureChannels();
            RebuildClipLookup();
            ApplyBaseVolumes();
        }

        /// <summary>5채널 AudioSource 가 없으면 만들어서 반드시 독립 소스 5개가 존재하게 한다.</summary>
        public void EnsureChannels()
        {
            commentarySource = EnsureChannel(commentarySource, NameCommentary, true, 0, false, 64);
            cutsceneSource = EnsureChannel(cutsceneSource, NameCutscene, true, 32, false, 32);
            hoofStepLoop = EnsureChannel(hoofStepLoop, NameHoof, false, 128, true, 16);
            crowdCheerLoop = EnsureChannel(crowdCheerLoop, NameCrowd, false, 160, true, 32);
            sfxSource = EnsureChannel(sfxSource, NameSfx, false, 64, false, 4);
        }

        private AudioSource EnsureChannel(AudioSource src, string childName, bool dedicatedObject, int priority, bool loop, int capacity)
        {
            if (src == null)
            {
                Transform t = transform.Find(childName);
                if (t != null) src = t.GetComponent<AudioSource>();
                if (src == null)
                {
                    GameObject go = new GameObject(childName);
                    go.transform.SetParent(transform, false);
                    go.transform.localPosition = Vector3.zero;
                    src = go.AddComponent<AudioSource>();
                }
            }
            src.playOnAwake = false;
            src.loop = loop;
            src.spatialBlend = 0f;     // 2D 방송 믹스
            src.priority = priority;
            src.dopplerLevel = 0f;
            src.volume = 0f;
            src.name = childName;
            return src;
        }

        private void RebuildClipLookup()
        {
            _clipByKey.Clear();
            if (commentaryClips == null) return;
            for (int i = 0; i < commentaryClips.Length; i++)
            {
                AudioClip c = commentaryClips[i];
                if (c != null) _clipByKey[c.name] = c;
            }
        }

        private void ApplyBaseVolumes()
        {
            if (commentarySource != null) { commentarySource.volume = commentaryVolume * _commentaryDuck; commentarySource.loop = false; }
            if (cutsceneSource != null) { cutsceneSource.volume = cutsceneVolume; cutsceneSource.loop = false; }
            if (hoofStepLoop != null) hoofStepLoop.volume = 0f;
            if (crowdCheerLoop != null) crowdCheerLoop.volume = 0f;
            if (sfxSource != null) sfxSource.volume = sfxVolume;
        }

        public void RebuildClips()
        {
            RebuildClipLookup();
        }

        // ──────────────────────────────────────────────────────────────
        //  채널 1 · 해설
        // ──────────────────────────────────────────────────────────────
        public AudioClip GetCommentaryClip(string key)
        {
            if (string.IsNullOrEmpty(key)) return null;
            if (_clipByKey.Count == 0) RebuildClipLookup();
            AudioClip c;
            return _clipByKey.TryGetValue(key, out c) ? c : null;
        }

        /// <summary>해설 mp3 재생. 이 메서드는 컷신과 완전히 무관한 CommentarySource 에서만 재생한다.</summary>
        public void PlayCommentary(string key, float volumeScale = 1f)
        {
            EnsureChannels();
            AudioClip clip = GetCommentaryClip(key);
            if (clip == null)
            {
                Debug.LogWarning("[BroadcastAudio] 해설 클립을 찾을 수 없음: " + key);
                return;
            }
            commentarySource.Stop();
            commentarySource.clip = clip;
            commentarySource.pitch = 1f;
            commentarySource.volume = Mathf.Clamp01(commentaryVolume * _commentaryDuck * volumeScale);
            commentarySource.Play();
        }

        public void StopCommentary()
        {
            if (commentarySource != null) commentarySource.Stop();
        }

        public void PlayOpening() { PlayCommentary("opening"); }
        public void PlayUltimateCommentary(RacerData racer)
        {
            if (racer != null) PlayCommentary(racer.commentaryKey);
        }
        public void PlayPenaltyCommentary(RacerData racer)
        {
            if (racer != null && !string.IsNullOrEmpty(racer.penaltyVoiceKey)) PlayCommentary(racer.penaltyVoiceKey);
        }
        public void PlayFinishLoser() { PlayCommentary("finish_loser"); }

        /// <summary>컷신 중에도 해설을 절대 멈추지 않는다 — 볼륨만 살짝 낮춰(0.85) 들리게 유지.</summary>
        public void OnCutsceneStarted()
        {
            EnsureChannels();
            _commentaryDuck = 0.85f;
            cutsceneSource.Stop();
            cutsceneSource.clip = null;
            cutsceneSource.volume = cutsceneVolume;
            cutsceneSource.pitch = 1f;
            if (commentarySource != null)
            {
                // ★ 해설은 pause/mute 하지 않는다 (필요하면 볼륨만 유지)
                commentarySource.volume = Mathf.Clamp01(commentaryVolume * _commentaryDuck);
            }
        }

        public void OnCutsceneEnded()
        {
            _commentaryDuck = 1f;
            if (commentarySource != null) commentarySource.volume = commentaryVolume;
            if (cutsceneSource != null) cutsceneSource.volume = cutsceneVolume;
        }

        // ──────────────────────────────────────────────────────────────
        //  채널 5 · 효과음
        // ──────────────────────────────────────────────────────────────
        public void PlayStartBell() { PlayOneShot(startBellClip, 1f); }
        public void PlayUltBoom() { PlayOneShot(ultBoomClip, 1f); }
        public void PlayFinishFanfare() { PlayOneShot(finishFanfareClip, 1f); }
        public void PlayPenaltyBuzz() { PlayOneShot(startBellClip, 0.35f); }

        private void PlayOneShot(AudioClip clip, float scale)
        {
            EnsureChannels();
            if (clip == null) return;
            sfxSource.PlayOneShot(clip, Mathf.Clamp01(sfxVolume * scale));
        }

        // ──────────────────────────────────────────────────────────────
        //  채널 3·4 · 루프 (발굽 / 관중)
        // ──────────────────────────────────────────────────────────────
        public void StartLoops()
        {
            EnsureChannels();
            if (hoofStepLoop.clip == null) hoofStepLoop.clip = hoofLoopClip;
            if (crowdCheerLoop.clip == null) crowdCheerLoop.clip = crowdLoopClip;
            hoofStepLoop.loop = true;
            crowdCheerLoop.loop = true;
            hoofStepLoop.volume = 0f;
            crowdCheerLoop.volume = 0f;
            if (hoofStepLoop.clip != null && !hoofStepLoop.isPlaying) hoofStepLoop.Play();
            if (crowdCheerLoop.clip != null && !crowdCheerLoop.isPlaying) crowdCheerLoop.Play();
            _loopsOn = true;
        }

        public void StopLoops()
        {
            _loopsOn = false;
            if (hoofStepLoop != null) { hoofStepLoop.volume = 0f; hoofStepLoop.Stop(); }
            if (crowdCheerLoop != null) { crowdCheerLoop.volume = 0f; crowdCheerLoop.Stop(); }
        }

        /// <summary>
        /// 매 프레임 호출: 선두 속도(발굽 피치/볼륨)와 결승선 접근도(관중 함성·긴장도)를 반영.
        ///   leaderSpeedMps : 선두의 현재 속도(m/s, 기준 페이스 40 · 폭주 110~160)
        ///   tension01      : 0(경기 초반) → 1(결승선 직전)
        /// </summary>
        public void UpdateMix(float leaderSpeedMps, float tension01, bool running)
        {
            if (!_loopsOn) return;
            float tension = Mathf.Clamp01(tension01);
            float speed01 = Mathf.Clamp01(leaderSpeedMps / 130f);
            if (hoofStepLoop != null)
            {
                float targetVol = running ? hoofVolumeMax * Mathf.Lerp(0.45f, 1f, Mathf.Clamp01(tension * 0.5f + speed01 * 0.6f)) : 0f;
                hoofStepLoop.volume = Mathf.MoveTowards(hoofStepLoop.volume, targetVol, Time.unscaledDeltaTime * 2.5f);
                float targetPitch = Mathf.Lerp(hoofPitchMin, hoofPitchMax, Mathf.Clamp01(speed01 + tension * 0.25f));
                hoofStepLoop.pitch = Mathf.Lerp(hoofStepLoop.pitch <= 0f ? 1f : hoofStepLoop.pitch, targetPitch, 1f - Mathf.Exp(-6f * Time.unscaledDeltaTime));
            }
            if (crowdCheerLoop != null)
            {
                float targetVol = crowdVolumeMax * Mathf.Lerp(0.35f, 1f, tension);
                crowdCheerLoop.volume = Mathf.MoveTowards(crowdCheerLoop.volume, targetVol, Time.unscaledDeltaTime * 1.2f);
                float targetPitch = Mathf.Lerp(0.96f, 1.24f, tension);
                crowdCheerLoop.pitch = Mathf.Lerp(crowdCheerLoop.pitch <= 0f ? 1f : crowdCheerLoop.pitch, targetPitch, 1f - Mathf.Exp(-2f * Time.unscaledDeltaTime));
            }
        }

        // ──────────────────────────────────────────────────────────────
        //  전체 음소거 (HUD 소리 토글)
        // ──────────────────────────────────────────────────────────────
        public void SetMuted(bool muted)
        {
            _muted = muted;
            AudioListener.volume = muted ? 0f : 1f;
        }

        public bool ToggleMute()
        {
            SetMuted(!_muted);
            return _muted;
        }

        /// <summary>새 레이스 시작 전 초기화</summary>
        public void ResetForNewRace()
        {
            EnsureChannels();
            StopLoops();
            if (commentarySource != null) commentarySource.Stop();
            if (sfxSource != null) sfxSource.Stop();
            if (cutsceneSource != null) { cutsceneSource.Stop(); cutsceneSource.clip = null; }
            _commentaryDuck = 1f;
            ApplyBaseVolumes();
        }
    }
}
