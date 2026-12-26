/// 숫자 유틸 (Dart 의 `num.clamp` 는 num 을 반환하므로 double/int 전용 헬퍼를 사용)
double clampDouble(double v, double lo, double hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

int clampInt(int v, int lo, int hi) {
  if (v < lo) return lo;
  if (v > hi) return hi;
  return v;
}

/// 0.0 ~ 1.0 사이로 정규화
double normalize01(double v) => clampDouble(v, 0.0, 1.0);
