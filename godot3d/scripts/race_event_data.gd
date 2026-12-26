class_name RaceEventData
extends RefCounted
## 레이스 이벤트 1건 (필살기 폭주 또는 단점 패널티) — 최종 타임라인 기준.

const KIND_ULTIMATE := 0
const KIND_PENALTY := 1

var time: float = 0.0            # 발동 시각(초, 레이스 시작 기준)
var duration: float = 0.0        # 폭주/패널티 지속(초) — 실제로 지속한 시간
var racer_index: int = 0
var kind: int = KIND_ULTIMATE
var code: String = ""            # "ult_dabi" / "pen_dabi" …
var title: String = ""           # "펄럭펄럭 비행" / "쉬야 타임..." …
var effect: String = ""          # "fly" / "pee" …
var is_good: bool = true
var speed_multiplier: float = 1.0  # 폭주 배율(2.8~4.0x) 또는 패널티 배율(0~0.35x)
var target_passes: int = 0       # 발동 시 한 방에 넘겠다고 잡은 라이벌 수(2~4)
var passes: int = 0              # 실제로 제친 라이벌 수

func end_time() -> float:
	return time + duration

func is_ultimate() -> bool:
	return kind == KIND_ULTIMATE
