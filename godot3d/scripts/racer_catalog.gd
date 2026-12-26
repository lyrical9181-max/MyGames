class_name RacerCatalog
extends RefCounted
## 헤이루저 8인 캐릭터 카탈로그 + 트랙/레이스 상수.
## 값은 Unity판 RacerData.cs / tools/verify_fairness.py 의 PARAMS 와 1:1 로 유지된다.
## (10,000판 Monte Carlo 검증: 우승·꼴찌 모두 12.5%)
## v4.0 3D GLB 모델 정보 (전부 CC0 — assets/models3d/CREDITS.txt):
##   model_file   = assets/models3d/ 안의 .glb 파일명 (Skeleton3D + AnimationPlayer 내장)
##   model_height = 정규화 목표 키(m, 1.8~2.4) — AABB 높이를 이 값에 맞추고 발바닥을 y=0 에 접지
##   run_clips    = 질주(달리기) 클립 후보 — AnimationPlayer 안의 실제 클립명(접미사 일치)

const TRACK_LENGTH := 1000.0
const LANE_COUNT := 8
const LANE_WIDTH := 5.0
const BASE_PACE := 60.0          # 기준 페이스 (1000m / 약 16.7초 — v4.0: v3.1 대비 1.5배 빠른 경주)
const DT := 1.0 / 60.0

static var _all: Array = []

static func all() -> Array:
	if _all.is_empty():
		_all = _build()
	return _all

static func count() -> int:
	return 8

static func by_index(index: int) -> Dictionary:
	var a: Array = all()
	if index < 0 or index >= a.size():
		return a[0]
	return a[index]

static func by_id(id: String) -> Dictionary:
	var a: Array = all()
	for r in a:
		if r.id == id:
			return r
	return {}

static func index_of(id: String) -> int:
	var a: Array = all()
	for i in a.size():
		if a[i].id == id:
			return i
	return -1

static func lane_x(lane_index: int) -> float:
	return (float(lane_index) - float(LANE_COUNT - 1) * 0.5) * LANE_WIDTH

static func commentary_keys() -> Array:
	return [
		"opening",
		"dabi_ult", "nyangmurabi_ult", "sittungba_ult", "ramjwi_ult",
		"geobukking_ult", "cheezepang_ult", "capybaratte_ult", "penguin_ult",
		"dabi_pen", "finish_loser",
	]

static func _r(d: Dictionary) -> Dictionary:
	return d

static func _build() -> Array:
	return [
		_r({
			"id": "dabi", "display_name": "다비", "number": 1, "title": "귀 펄럭 비글",
			"species": "수컷 비글", "personality": "귀를 펄럭이며 신나게 달리는 수컷 비글",
			"color": Color.hex(0x8B5A2BFF), "accent_color": Color.hex(0xD9B382FF), "emoji": "🐶",
			"skill_name": "펄럭펄럭 비행", "skill_desc": "귀가 펄럭거리며 공중으로 날아올라 엄청 빨라진다!",
			"penalty_name": "쉬야 타임...", "penalty_desc": "갑자기 멈춰서 오줌 싸느라 시간을 버린다",
			"ultimate_effect": "fly", "penalty_effect": "pee",
			"cutscene_key": "dabi", "commentary_key": "dabi_ult", "penalty_voice_key": "dabi_pen", "character_art_key": "dabi",
			"model_file": "dabi.glb", "model_height": 2.15, "run_clips": ["Gallop"],
			"wobble": 0.09,
			"skill_probability": 0.55, "skill_counts": [1, 2, 3], "skill_count_weights": [0.40, 0.40, 0.20],
			"surge_multiplier": 3.0, "surge_duration": 1.8,
			"penalty_probability": 0.45, "penalty_counts": [1, 2], "penalty_count_weights": [0.60, 0.40],
			"penalty_multiplier": 0.0, "penalty_duration": 1.8,
		}),
		_r({
			"id": "nyangmurabi", "display_name": "냥무라비", "number": 2, "title": "떠돌이 사무라이",
			"species": "삿갓 쓴 사무라이 강아지", "personality": "삼각 삿갓을 눌러쓰고 눈 감은 채 칼을 양손으로 쥐고 있다",
			"color": Color.hex(0xD62828FF), "accent_color": Color.hex(0xC9A15AFF), "emoji": "⚔️",
			"skill_name": "일섬!!", "skill_desc": "번개 베기 섬광과 함께 선두를 단숨에 추월한다! (4.0x 최속 폭주)",
			"penalty_name": "평소엔 명상 중...", "penalty_desc": "거의 제자리걸음 — 일섬이 터지지 않으면 그대로 진다",
			"ultimate_effect": "issen", "penalty_effect": "zzz",
			"cutscene_key": "nyangmurabi", "commentary_key": "nyangmurabi_ult", "penalty_voice_key": "", "character_art_key": "nyangmurabi",
			"model_file": "nyangmurabi.glb", "model_height": 2.05, "run_clips": ["Gallop"],
			"wobble": 0.08,
			"skill_probability": 0.55, "skill_counts": [1, 2], "skill_count_weights": [0.60, 0.40],
			"surge_multiplier": 4.0, "surge_duration": 1.5,
			"penalty_probability": 0.40, "penalty_counts": [1, 2], "penalty_count_weights": [0.70, 0.30],
			"penalty_multiplier": 0.10, "penalty_duration": 1.8,
		}),
		_r({
			"id": "sittungba", "display_name": "시뚱바", "number": 3, "title": "노란 먹보",
			"species": "먹이 앞에선 폭주족", "personality": "앞에 먹이가 보이면 엄청 빨리 달린다",
			"color": Color.hex(0xF4B400FF), "accent_color": Color.hex(0xD98E00FF), "emoji": "🍖",
			"skill_name": "떼굴떼굴!", "skill_desc": "지 혼자 발 걸려 넘어지면 공처럼 굴러가며 폭풍 가속!",
			"penalty_name": "냠냠...", "penalty_desc": "중간중간 먹이 먹느라 멈춘다",
			"ultimate_effect": "roll", "penalty_effect": "snack",
			"cutscene_key": "sittungba", "commentary_key": "sittungba_ult", "penalty_voice_key": "", "character_art_key": "sittungba",
			"model_file": "sittungba.glb", "model_height": 1.9, "run_clips": ["Run"],
			"wobble": 0.10,
			"skill_probability": 0.55, "skill_counts": [1, 2], "skill_count_weights": [0.50, 0.50],
			"surge_multiplier": 2.8, "surge_duration": 1.8,
			"penalty_probability": 0.65, "penalty_counts": [1, 2, 3], "penalty_count_weights": [0.35, 0.40, 0.25],
			"penalty_multiplier": 0.0, "penalty_duration": 1.4,
		}),
		_r({
			"id": "ramjwi", "display_name": "람쥐썬더", "number": 4, "title": "천둥 망치",
			"species": "토르 망치 든 챔피언", "personality": "토르 망치를 들고 우쭐하게 멋진 포즈로 달린다",
			"color": Color.hex(0x4361EEFF), "accent_color": Color.hex(0xFFD166FF), "emoji": "⚡",
			"skill_name": "번개 돌진!", "skill_desc": "갑자기 번개를 타고 공중에 살짝 떠서 망치를 잡고 날아간다!",
			"penalty_name": "폼 잡는 중...", "penalty_desc": "멋진 포즈를 잡느라 잠깐 주춤한다",
			"ultimate_effect": "thunder", "penalty_effect": "pose",
			"cutscene_key": "ramjwi", "commentary_key": "ramjwi_ult", "penalty_voice_key": "", "character_art_key": "ramjwi",
			"model_file": "ramjwi.glb", "model_height": 2.35, "run_clips": ["Gallop"],
			"wobble": 0.10,
			"skill_probability": 0.55, "skill_counts": [1, 2], "skill_count_weights": [0.50, 0.50],
			"surge_multiplier": 3.4, "surge_duration": 1.6,
			"penalty_probability": 0.45, "penalty_counts": [1, 2], "penalty_count_weights": [0.55, 0.45],
			"penalty_multiplier": 0.20, "penalty_duration": 1.5,
		}),
		_r({
			"id": "geobukking", "display_name": "거북킹", "number": 5, "title": "로켓 등껍질",
			"species": "느긋한 초록 거북", "personality": "느긋하게 기어가다가도 등껍질 로켓이 점화되면 하늘을 뚫는다",
			"color": Color.hex(0x2A9D8FFF), "accent_color": Color.hex(0xF2C14EFF), "emoji": "🐢",
			"skill_name": "로켓 점화!!", "skill_desc": "등껍질 로켓 점화로 하늘을 뚫고 날아간다!",
			"penalty_name": "어억 뒤집힘...", "penalty_desc": "가끔 뒤집혀서 다리만 버둥거린다",
			"ultimate_effect": "rocket", "penalty_effect": "flip",
			"cutscene_key": "geobukking", "commentary_key": "geobukking_ult", "penalty_voice_key": "", "character_art_key": "geobukking",
			"model_file": "geobukking.glb", "model_height": 2.25, "run_clips": ["Gallop"],
			"wobble": 0.07,
			"skill_probability": 0.55, "skill_counts": [1, 2], "skill_count_weights": [0.50, 0.50],
			"surge_multiplier": 3.6, "surge_duration": 1.6,
			"penalty_probability": 0.45, "penalty_counts": [1, 2], "penalty_count_weights": [0.55, 0.45],
			"penalty_multiplier": 0.25, "penalty_duration": 1.5,
		}),
		_r({
			"id": "cheezepang", "display_name": "치즈팡", "number": 6, "title": "통통 치즈냥",
			"species": "통통한 치즈 고양이", "personality": "온몸이 치즈 무늬인 통통 고양이",
			"color": Color.hex(0xF77F00FF), "accent_color": Color.hex(0xFFD166FF), "emoji": "🐱",
			"skill_name": "우다다 폭발!!", "skill_desc": "우다다 모드가 켜지면 무적 질주!",
			"penalty_name": "깜짝이야!", "penalty_desc": "앞사람이 낸 소리에 놀라서 제자리 점프",
			"ultimate_effect": "udada", "penalty_effect": "jump",
			"cutscene_key": "cheezepang", "commentary_key": "cheezepang_ult", "penalty_voice_key": "", "character_art_key": "cheezepang",
			"model_file": "cheezepang.glb", "model_height": 1.85, "run_clips": ["Gallop"],
			"wobble": 0.10,
			"skill_probability": 0.55, "skill_counts": [1, 2], "skill_count_weights": [0.50, 0.50],
			"surge_multiplier": 3.2, "surge_duration": 1.7,
			"penalty_probability": 0.55, "penalty_counts": [1, 2], "penalty_count_weights": [0.65, 0.35],
			"penalty_multiplier": 0.0, "penalty_duration": 0.9,
		}),
		_r({
			"id": "capybaratte", "display_name": "카피바라떼", "number": 7, "title": "귤 얹은 평화주의자",
			"species": "머리 위에 귤을 올린 카피바라", "personality": "머리 위에 귤을 올리고 세상 평온하게 산책한다",
			"color": Color.hex(0x4ECDC4FF), "accent_color": Color.hex(0xFF9F1CFF), "emoji": "🍊",
			"skill_name": "귤 떨어져!!", "skill_desc": "귤이 떨어지기 직전, 공포의 100m 질주!",
			"penalty_name": "평온 산책", "penalty_desc": "세상 평온하게 느릿느릿 산책한다",
			"ultimate_effect": "citrus", "penalty_effect": "stroll",
			"cutscene_key": "capybaratte", "commentary_key": "capybaratte_ult", "penalty_voice_key": "", "character_art_key": "capybaratte",
			"model_file": "capybaratte.glb", "model_height": 2.3, "run_clips": ["Gallop"],
			"wobble": 0.06,
			"skill_probability": 0.52, "skill_counts": [1, 2], "skill_count_weights": [0.55, 0.45],
			"surge_multiplier": 3.3, "surge_duration": 1.7,
			"penalty_probability": 0.50, "penalty_counts": [1, 2], "penalty_count_weights": [0.55, 0.45],
			"penalty_multiplier": 0.35, "penalty_duration": 1.5,
		}),
		_r({
			"id": "penguin", "display_name": "펭귄총사", "number": 8, "title": "뒤뚱 총사",
			"species": "뒤뚱뒤뚱 펭귄", "personality": "뒤뚱뒤뚱 걷지만 배로는 누구보다 빠르다",
			"color": Color.hex(0x1D70B8FF), "accent_color": Color.hex(0xFF9F1CFF), "emoji": "🐧",
			"skill_name": "배 슬라이딩~", "skill_desc": "배로 슬라이딩 타며 빙판처럼 쭉 미끄러진다!",
			"penalty_name": "어? 너무 갔네...", "penalty_desc": "너무 잘 미끄러져서 가끔 코스 이탈",
			"ultimate_effect": "slide", "penalty_effect": "offtrack",
			"cutscene_key": "penguin", "commentary_key": "penguin_ult", "penalty_voice_key": "", "character_art_key": "penguin",
			"model_file": "penguin.glb", "model_height": 1.85, "run_clips": ["Move"],
			"wobble": 0.10,
			"skill_probability": 0.55, "skill_counts": [1, 2], "skill_count_weights": [0.55, 0.45],
			"surge_multiplier": 3.1, "surge_duration": 1.8,
			"penalty_probability": 0.45, "penalty_counts": [1], "penalty_count_weights": [1.0],
			"penalty_multiplier": 0.05, "penalty_duration": 1.6,
		}),
	]

static func surge_multipliers_in_range() -> bool:
	for r in all():
		if float(r.surge_multiplier) < 2.8 - 0.0001 or float(r.surge_multiplier) > 4.0 + 0.0001:
			return false
	return true
