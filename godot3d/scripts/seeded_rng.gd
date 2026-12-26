class_name SeededRng
extends RefCounted
## 시드 기반 결정론적 난수 (MINSTD Lehmer — tools/verify_fairness.py · Unity RaceEngine.cs 와 동일)

var _s: int = 1

func _init(seed_value: int = 1) -> void:
	var a: int = (-seed_value) if seed_value < 0 else seed_value
	_s = (a % 2147483646) + 1

func _next() -> int:
	_s = (_s * 48271) % 2147483647
	return _s

func next_double() -> float:
	return float(_next()) / 2147483647.0

func range_f(a: float, b: float) -> float:
	return a + (b - a) * next_double()

func next_index(max_exclusive: int) -> int:
	return int(_next() % max_exclusive)

func chance(p: float) -> bool:
	return next_double() < p
