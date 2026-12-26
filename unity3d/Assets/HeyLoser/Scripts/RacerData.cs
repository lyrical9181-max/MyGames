using System;
using System.Collections.Generic;
using UnityEngine;

namespace HeyLoser
{
    /// <summary>주자의 현재 연출 상태 (애니메이션/이펙트 전환용)</summary>
    public enum RacerState
    {
        Idle,        // 출발 대기 (로비/카운트다운)
        Running,     // 질주 중
        Ultimate,    // 필살기 폭풍 가속 중
        Penalty,     // 단점(패널티) 발동 중
        Finished     // 결승선 통과
    }

    /// <summary>레이스 이벤트 종류</summary>
    public enum RaceEventKind
    {
        Ultimate,   // 필살기 (폭풍 가속)
        Penalty     // 단점 (급감속/정지)
    }

    /// <summary>
    /// 헤이루저 8인 캐릭터 정의 + 레이스 밸런스 파라미터.
    /// 값은 `tools/verify_fairness.py` (10,000판 Monte Carlo 검증)의 PARAMS 와 1:1로 유지된다.
    /// </summary>
    [Serializable]
    public class RacerData
    {
        [Header("기본 정보")]
        public string id;             // 'dabi' … (에셋 파일명 키)
        public string displayName;    // 다비
        public int number;            // 1 ~ 8 (번호표)
        public string title;          // 별명/태그
        public string species;        // 종/정체성 한 줄
        public string personality;    // 한 줄 성격
        public Color color = Color.white;        // 대표 색
        public Color accentColor = Color.white;  // 포인트 색
        public string emoji;

        [Header("필살기 / 단점")]
        public string skillName;
        public string skillDesc;
        public string penaltyName;
        public string penaltyDesc;
        public string ultimateEffect;  // fly | issen | roll | thunder | rocket | udada | citrus | slide
        public string penaltyEffect;   // pee | zzz | snack | pose | flip | jump | stroll | offtrack

        [Header("에셋 키")]
        public string cutsceneKey;       // StreamingAssets/Cutscenes/{cutsceneKey}.mp4
        public string commentaryKey;     // Audio/Commentary/{commentaryKey}.mp3 (필살기 해설)
        public string penaltyVoiceKey;   // Audio/Commentary/{penaltyVoiceKey}.mp3 (없으면 "")
        public string characterArtKey;   // Art/Characters/{characterArtKey}_cutout.png

        [Header("레이스 파라미터 (verify_fairness.py 와 동일)")]
        public float wobble = 0.10f;
        [Tooltip("레이스 시작 시 필살기 발동 확률")] public float skillProbability = 0.55f;
        public int[] skillCounts = new int[] { 1 };
        public float[] skillCountWeights = new float[] { 1f };
        [Tooltip("폭풍 가속 배율 (2.8 ~ 4.0x)")] public float surgeMultiplier = 3.0f;
        [Tooltip("폭주 최대 지속(초)")] public float surgeDuration = 1.6f;
        [Tooltip("레이스 시작 시 단점 발동 확률")] public float penaltyProbability = 0.45f;
        public int[] penaltyCounts = new int[] { 1 };
        public float[] penaltyCountWeights = new float[] { 1f };
        [Tooltip("단점 중 속도 배율 (0 = 완전 정지)")] public float penaltyMultiplier = 0.2f;
        public float penaltyDuration = 1.5f;

        // ── 런타임 상태 (직렬화 제외) ──────────────────────────────
        [NonSerialized] public RacerState state = RacerState.Idle;

        public Color uiColor { get { return new Color(color.r, color.g, color.b, 1f); } }
        public string hexColor { get { return ColorUtility.ToHtmlStringRGB(color); } }
    }

    /// <summary>
    /// 헤이루저 8인 카탈로그 (번호 1~8 순서 고정 — 레인 번호와 1:1).
    /// </summary>
    public static class RacerCatalog
    {
        public const int Count = 8;

        private static RacerData[] _all;

        public static RacerData[] All
        {
            get
            {
                if (_all == null) _all = Build();
                return _all;
            }
        }

        public static RacerData ByIndex(int index)
        {
            RacerData[] all = All;
            if (index < 0 || index >= all.Length) return all[0];
            return all[index];
        }

        public static RacerData ById(string id)
        {
            if (string.IsNullOrEmpty(id)) return null;
            RacerData[] all = All;
            for (int i = 0; i < all.Length; i++)
            {
                if (all[i].id == id) return all[i];
            }
            return null;
        }

        public static int IndexOf(string id)
        {
            RacerData[] all = All;
            for (int i = 0; i < all.Length; i++)
            {
                if (all[i].id == id) return i;
            }
            return -1;
        }

        /// <summary>해설 mp3 키 목록 (HUD/오디오 매니저가 이름으로 클립을 찾을 때 사용)</summary>
        public static readonly string[] CommentaryKeys =
        {
            "opening",
            "dabi_ult", "nyangmurabi_ult", "sittungba_ult", "ramjwi_ult",
            "geobukking_ult", "cheezepang_ult", "capybaratte_ult", "penguin_ult",
            "dabi_pen", "finish_loser"
        };

        /// <summary>폭풍 가속 배율이 2.8~4.0 범위인지 점검 (디버그/검증용)</summary>
        public static bool SurgeMultipliersInRange()
        {
            RacerData[] all = All;
            for (int i = 0; i < all.Length; i++)
            {
                if (all[i].surgeMultiplier < 2.8f - 1e-4f || all[i].surgeMultiplier > 4.0f + 1e-4f) return false;
            }
            return true;
        }

        private static Color Hex(uint rgb)
        {
            return new Color(((rgb >> 16) & 0xFF) / 255f, ((rgb >> 8) & 0xFF) / 255f, (rgb & 0xFF) / 255f, 1f);
        }

        private static RacerData[] Build()
        {
            return new RacerData[]
            {
                new RacerData
                {
                    id = "dabi", displayName = "다비", number = 1, title = "귀 펄럭 비글", species = "수컷 비글",
                    personality = "귀를 펄럭이며 신나게 달리는 수컷 비글",
                    color = Hex(0x8B5A2B), accentColor = Hex(0xD9B382), emoji = "🐶",
                    skillName = "펄럭펄럭 비행", skillDesc = "귀가 펄럭거리며 공중으로 날아올라 엄청 빨라진다!",
                    penaltyName = "쉬야 타임...", penaltyDesc = "갑자기 멈춰서 오줌 싸느라 시간을 버린다",
                    ultimateEffect = "fly", penaltyEffect = "pee",
                    cutsceneKey = "dabi", commentaryKey = "dabi_ult", penaltyVoiceKey = "dabi_pen", characterArtKey = "dabi",
                    wobble = 0.09f,
                    skillProbability = 0.55f, skillCounts = new[] { 1, 2, 3 }, skillCountWeights = new[] { 0.40f, 0.40f, 0.20f },
                    surgeMultiplier = 3.0f, surgeDuration = 1.8f,
                    penaltyProbability = 0.45f, penaltyCounts = new[] { 1, 2 }, penaltyCountWeights = new[] { 0.60f, 0.40f },
                    penaltyMultiplier = 0.0f, penaltyDuration = 1.8f,
                },
                new RacerData
                {
                    id = "nyangmurabi", displayName = "냥무라비", number = 2, title = "떠돌이 사무라이", species = "삿갓 쓴 사무라이 강아지",
                    personality = "삼각 삿갓을 눌러쓰고 눈 감은 채 칼을 양손으로 쥐고 있다",
                    color = Hex(0xD62828), accentColor = Hex(0xC9A15A), emoji = "⚔️",
                    skillName = "일섬!!", skillDesc = "번개 베기 섬광과 함께 선두를 단숨에 추월한다! (4.0x 최속 폭주)",
                    penaltyName = "평소엔 명상 중...", penaltyDesc = "거의 제자리걸음 — 일섬이 터지지 않으면 그대로 진다",
                    ultimateEffect = "issen", penaltyEffect = "zzz",
                    cutsceneKey = "nyangmurabi", commentaryKey = "nyangmurabi_ult", penaltyVoiceKey = "", characterArtKey = "nyangmurabi",
                    wobble = 0.08f,
                    skillProbability = 0.55f, skillCounts = new[] { 1, 2 }, skillCountWeights = new[] { 0.60f, 0.40f },
                    surgeMultiplier = 4.0f, surgeDuration = 1.5f,
                    penaltyProbability = 0.40f, penaltyCounts = new[] { 1, 2 }, penaltyCountWeights = new[] { 0.70f, 0.30f },
                    penaltyMultiplier = 0.10f, penaltyDuration = 1.8f,
                },
                new RacerData
                {
                    id = "sittungba", displayName = "시뚱바", number = 3, title = "노란 먹보", species = "먹이 앞에선 폭주족",
                    personality = "앞에 먹이가 보이면 엄청 빨리 달린다",
                    color = Hex(0xF4B400), accentColor = Hex(0xD98E00), emoji = "🍖",
                    skillName = "떼굴떼굴!", skillDesc = "지 혼자 발 걸려 넘어지면 공처럼 굴러가며 폭풍 가속!",
                    penaltyName = "냠냠...", penaltyDesc = "중간중간 먹이 먹느라 멈춘다",
                    ultimateEffect = "roll", penaltyEffect = "snack",
                    cutsceneKey = "sittungba", commentaryKey = "sittungba_ult", penaltyVoiceKey = "", characterArtKey = "sittungba",
                    wobble = 0.10f,
                    skillProbability = 0.55f, skillCounts = new[] { 1, 2 }, skillCountWeights = new[] { 0.50f, 0.50f },
                    surgeMultiplier = 2.8f, surgeDuration = 1.8f,
                    penaltyProbability = 0.65f, penaltyCounts = new[] { 1, 2, 3 }, penaltyCountWeights = new[] { 0.35f, 0.40f, 0.25f },
                    penaltyMultiplier = 0.0f, penaltyDuration = 1.4f,
                },
                new RacerData
                {
                    id = "ramjwi", displayName = "람쥐썬더", number = 4, title = "천둥 망치", species = "토르 망치 든 챔피언",
                    personality = "토르 망치를 들고 우쭐하게 멋진 포즈로 달린다",
                    color = Hex(0x4361EE), accentColor = Hex(0xFFD166), emoji = "⚡",
                    skillName = "번개 돌진!", skillDesc = "갑자기 번개를 타고 공중에 살짝 떠서 망치를 잡고 날아간다!",
                    penaltyName = "폼 잡는 중...", penaltyDesc = "멋진 포즈를 잡느라 잠깐 주춤한다",
                    ultimateEffect = "thunder", penaltyEffect = "pose",
                    cutsceneKey = "ramjwi", commentaryKey = "ramjwi_ult", penaltyVoiceKey = "", characterArtKey = "ramjwi",
                    wobble = 0.10f,
                    skillProbability = 0.55f, skillCounts = new[] { 1, 2 }, skillCountWeights = new[] { 0.50f, 0.50f },
                    surgeMultiplier = 3.4f, surgeDuration = 1.6f,
                    penaltyProbability = 0.45f, penaltyCounts = new[] { 1, 2 }, penaltyCountWeights = new[] { 0.55f, 0.45f },
                    penaltyMultiplier = 0.20f, penaltyDuration = 1.5f,
                },
                new RacerData
                {
                    id = "geobukking", displayName = "거북킹", number = 5, title = "로켓 등껍질", species = "느긋한 초록 거북",
                    personality = "느긋하게 기어가다가도 등껍질 로켓이 점화되면 하늘을 뚫는다",
                    color = Hex(0x2A9D8F), accentColor = Hex(0xF2C14E), emoji = "🐢",
                    skillName = "로켓 점화!!", skillDesc = "등껍질 로켓 점화로 하늘을 뚫고 날아간다!",
                    penaltyName = "어억 뒤집힘...", penaltyDesc = "가끔 뒤집혀서 다리만 버둥거린다",
                    ultimateEffect = "rocket", penaltyEffect = "flip",
                    cutsceneKey = "geobukking", commentaryKey = "geobukking_ult", penaltyVoiceKey = "", characterArtKey = "geobukking",
                    wobble = 0.07f,
                    skillProbability = 0.55f, skillCounts = new[] { 1, 2 }, skillCountWeights = new[] { 0.50f, 0.50f },
                    surgeMultiplier = 3.6f, surgeDuration = 1.6f,
                    penaltyProbability = 0.45f, penaltyCounts = new[] { 1, 2 }, penaltyCountWeights = new[] { 0.55f, 0.45f },
                    penaltyMultiplier = 0.25f, penaltyDuration = 1.5f,
                },
                new RacerData
                {
                    id = "cheezepang", displayName = "치즈팡", number = 6, title = "통통 치즈냥", species = "통통한 치즈 고양이",
                    personality = "온몸이 치즈 무늬인 통통 고양이",
                    color = Hex(0xF77F00), accentColor = Hex(0xFFD166), emoji = "🐱",
                    skillName = "우다다 폭발!!", skillDesc = "우다다 모드가 켜지면 무적 질주!",
                    penaltyName = "깜짝이야!", penaltyDesc = "앞사람이 낸 소리에 놀라서 제자리 점프",
                    ultimateEffect = "udada", penaltyEffect = "jump",
                    cutsceneKey = "cheezepang", commentaryKey = "cheezepang_ult", penaltyVoiceKey = "", characterArtKey = "cheezepang",
                    wobble = 0.10f,
                    skillProbability = 0.55f, skillCounts = new[] { 1, 2 }, skillCountWeights = new[] { 0.50f, 0.50f },
                    surgeMultiplier = 3.2f, surgeDuration = 1.7f,
                    penaltyProbability = 0.55f, penaltyCounts = new[] { 1, 2 }, penaltyCountWeights = new[] { 0.65f, 0.35f },
                    penaltyMultiplier = 0.0f, penaltyDuration = 0.9f,
                },
                new RacerData
                {
                    id = "capybaratte", displayName = "카피바라떼", number = 7, title = "귤 얹은 평화주의자", species = "머리 위에 귤을 올린 카피바라",
                    personality = "머리 위에 귤을 올리고 세상 평온하게 산책한다",
                    color = Hex(0x4ECDC4), accentColor = Hex(0xFF9F1C), emoji = "🍊",
                    skillName = "귤 떨어져!!", skillDesc = "귤이 떨어지기 직전, 공포의 100m 질주!",
                    penaltyName = "평온 산책", penaltyDesc = "세상 평온하게 느릿느릿 산책한다",
                    ultimateEffect = "citrus", penaltyEffect = "stroll",
                    cutsceneKey = "capybaratte", commentaryKey = "capybaratte_ult", penaltyVoiceKey = "", characterArtKey = "capybaratte",
                    wobble = 0.06f,
                    skillProbability = 0.52f, skillCounts = new[] { 1, 2 }, skillCountWeights = new[] { 0.55f, 0.45f },
                    surgeMultiplier = 3.3f, surgeDuration = 1.7f,
                    penaltyProbability = 0.50f, penaltyCounts = new[] { 1, 2 }, penaltyCountWeights = new[] { 0.55f, 0.45f },
                    penaltyMultiplier = 0.35f, penaltyDuration = 1.5f,
                },
                new RacerData
                {
                    id = "penguin", displayName = "펭귄총사", number = 8, title = "뒤뚱 총사", species = "뒤뚱뒤뚱 펭귄",
                    personality = "뒤뚱뒤뚱 걷지만 배로는 누구보다 빠르다",
                    color = Hex(0x1D70B8), accentColor = Hex(0xFF9F1C), emoji = "🐧",
                    skillName = "배 슬라이딩~", skillDesc = "배로 슬라이딩 타며 빙판처럼 쭉 미끄러진다!",
                    penaltyName = "어? 너무 갔네...", penaltyDesc = "너무 잘 미끄러져서 가끔 코스 이탈",
                    ultimateEffect = "slide", penaltyEffect = "offtrack",
                    cutsceneKey = "penguin", commentaryKey = "penguin_ult", penaltyVoiceKey = "", characterArtKey = "penguin",
                    wobble = 0.10f,
                    skillProbability = 0.55f, skillCounts = new[] { 1, 2 }, skillCountWeights = new[] { 0.55f, 0.45f },
                    surgeMultiplier = 3.1f, surgeDuration = 1.8f,
                    penaltyProbability = 0.45f, penaltyCounts = new[] { 1 }, penaltyCountWeights = new[] { 1.0f },
                    penaltyMultiplier = 0.05f, penaltyDuration = 1.6f,
                },
            };
        }
    }
}
