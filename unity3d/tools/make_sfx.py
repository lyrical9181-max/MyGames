#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
헤이루저 SFX 절차 합성 스크립트 (외부 음원 없이 numpy 로 직접 합성)
=====================================================================
출력: Assets/HeyLoser/Audio/SFX/
  - hoof_loop.wav       두구두구 발굽/발소리 루프 (1.6초, 심장 두근거리는 3연타 갤럽)
  - crowd_loop.wav      관중 함성 루프 (6초, "와아아아" 대역 노이즈 + 물결 변조)
  - start_bell.wav      출발 벨 + 신호총 "탕!" (1.5초)
  - ult_boom.wav        필살기 "쾅!" (라이저 → 서브 드롭 + 폭발 노이즈, 1.3초)
  - finish_fanfare.wav  결승 팡파르 (트럼펫 팡파레 + 심벌, 2.4초)
모두 44.1kHz · 16bit · mono WAV. numpy 만 있으면 재현 가능.
"""
import os
import wave

import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
OUT = os.path.join(ROOT, 'projects', 'hey_loser_unity', 'Assets', 'HeyLoser', 'Audio', 'SFX')
rng = np.random.default_rng(20261226)


def write_wav(name: str, x: np.ndarray, peak: float = 0.86):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    pcm = np.int16(np.clip(x, -1.0, 1.0) * 32767.0)
    path = os.path.join(OUT, name)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f'{name:<22} {len(x) / SR:5.2f}s  {os.path.getsize(path) // 1024:4d} KB  peak {np.max(np.abs(x)):.2f}')


def lowpass(x: np.ndarray, cutoff: float) -> np.ndarray:
    """간단한 1차 RC 저역 필터 (주파수 영역)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    X *= 1.0 / np.sqrt(1.0 + (f / cutoff) ** 2)
    return np.fft.irfft(X, n=len(x))


def bandpass(x: np.ndarray, lo: float, hi: float, order: float = 2.0) -> np.ndarray:
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1.0 / SR)
    hp = 1.0 / np.sqrt(1.0 + (lo / np.maximum(f, 1e-6)) ** (2 * order))
    lp = 1.0 / np.sqrt(1.0 + (f / hi) ** (2 * order))
    return np.fft.irfft(X * hp * lp, n=len(x))


def env_ad(t: np.ndarray, attack: float, decay: float) -> np.ndarray:
    e = np.minimum(t / max(attack, 1e-5), 1.0) * np.exp(-np.maximum(t - attack, 0.0) / max(decay, 1e-5))
    return e


def make_hoof_loop():
    """1.6초 = 4박자(각 0.4초) 안에 '다-다-둠' 3연타 갤럽. 정수 주기라 이음매가 매끄럽다."""
    dur = 1.6
    n = int(SR * dur)
    y = np.zeros(n)
    cycle = 0.4
    pattern = [(0.00, 0.95, 92.0), (0.085, 0.62, 104.0), (0.165, 0.85, 84.0)]  # (시작, 세기, 둔탁한 공명 Hz)
    for c in range(int(round(dur / cycle))):
        for k, (off, amp, f0) in enumerate(pattern):
            start = int((c * cycle + off) * SR)
            ln = int(0.13 * SR)
            tt = np.arange(ln) / SR
            # 둔탁한 발굽: 떨어지는 피치 + 짧은 노이즈 '틱'
            sweep = f0 * (1.0 + 0.9 * np.exp(-tt * 46.0))
            thud = np.sin(2 * np.pi * np.cumsum(sweep) / SR) * np.exp(-tt * 34.0)
            tick = bandpass(rng.standard_normal(ln), 700, 4200) * np.exp(-tt * 110.0) * 0.55
            body = (thud * 0.95 + tick) * amp * (0.86 + 0.14 * rng.random())
            end = min(n, start + ln)
            y[start:end] += body[:end - start]
            # 루프 경계를 넘어가는 꼬리(마지막 사이클은 1.6s 안에서 끝남 → 그대로)
    y = np.tanh(y * 1.25)
    write_wav('hoof_loop.wav', y, 0.80)


def make_crowd_loop():
    """6초 관중 함성: 대역 노이즈 + 느린 물결 변조 + 간간한 '와!' 상승. 앞뒤 0.6초 크로스페이드로 매끄러운 루프."""
    dur = 6.0
    fade = 0.6
    n = int(SR * (dur + fade))
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    # '와아아아' 대역: 250~2600 Hz + 포먼스 두 겹
    base = bandpass(noise, 220, 2400, 1.5)
    formant = bandpass(rng.standard_normal(n), 700, 1500, 2.0) * 0.5
    # 물결(함성의 출렁임): 0.5~1.4 Hz 합성 변조
    mod = (0.72 + 0.16 * np.sin(2 * np.pi * 0.55 * t + 0.3) + 0.10 * np.sin(2 * np.pi * 1.15 * t + 1.1)
           + 0.07 * np.sin(2 * np.pi * 2.3 * t + 2.0))
    y = (base + formant) * mod
    # 간간한 환호성 스위프 (2.3초 주기)
    for c in range(3):
        t0 = 0.9 + c * 2.3
        ln = int(0.5 * SR)
        st = int(t0 * SR)
        tt = np.arange(ln) / SR
        hz = 520.0 + 380.0 * np.sin(np.pi * tt / 0.5) ** 1.5
        voice = np.sin(2 * np.pi * np.cumsum(hz) / SR) * np.sin(np.pi * tt / 0.5) ** 2 * 0.12
        voice += bandpass(rng.standard_normal(ln), 900, 3200) * np.sin(np.pi * tt / 0.5) ** 2 * 0.16
        e = min(n, st + ln)
        y[st:e] += voice[:e - st]
    # 루프 이음매: 꼬리(fade)를 앞부분에 크로스페이드
    nf = int(fade * SR)
    n0 = n - nf
    head = y[:nf].copy()
    tail = y[n0:n0 + nf]
    w = np.linspace(0.0, 1.0, nf)
    out = y[nf:n0].copy()          # 길이 dur-fade
    # 결과 길이 dur: [앞 fade(테일+헤드 크로스) + 중간 + (없음)] → head 에 tail 을 섞고 그 뒤 중간을 붙인다
    mixed = tail * (1.0 - w) + head * w
    res = np.concatenate([mixed, y[nf:n0]])
    # res 길이 = fade + (dur-fade) = dur ✓
    write_wav('crowd_loop.wav', res, 0.62)


def make_start_bell():
    dur = 1.5
    n = int(SR * dur)
    t = np.arange(n) / SR
    y = np.zeros(n)
    # 신호총 '탕!'
    ln = int(0.35 * SR)
    tt = np.arange(ln) / SR
    bang = (bandpass(rng.standard_normal(ln), 120, 5200) * np.exp(-tt * 22.0) * 0.9
            + np.sin(2 * np.pi * 75 * tt) * np.exp(-tt * 16.0) * 0.9)
    y[:ln] += bang
    # 출발 벨 (두 개의 비화성 배음 + 3번 타격)
    for i, t0 in enumerate((0.22, 0.46)):
        ln2 = int(0.9 * SR)
        st = int(t0 * SR)
        tt = np.arange(ln2) / SR
        f = 1320.0
        bell = (np.sin(2 * np.pi * f * tt) * 0.6 + np.sin(2 * np.pi * f * 2.76 * tt) * 0.28
                + np.sin(2 * np.pi * f * 5.4 * tt) * 0.12) * np.exp(-tt * 6.5) * (0.9 if i == 0 else 0.7)
        e = min(n, st + ln2)
        y[st:e] += bell[:e - st]
    write_wav('start_bell.wav', np.tanh(y * 1.1), 0.86)


def make_ult_boom():
    dur = 1.3
    n = int(SR * dur)
    t = np.arange(n) / SR
    y = np.zeros(n)
    # 라이저 (0.00~0.28s): 위로 솟는 휘슬
    ln = int(0.30 * SR)
    tt = np.arange(ln) / SR
    hz = 180.0 * (1.0 + 7.0 * (tt / 0.30) ** 2)
    riser = np.sin(2 * np.pi * np.cumsum(hz) / SR) * (tt / 0.30) ** 1.6 * 0.55
    riser += bandpass(rng.standard_normal(ln), 800, 6000) * (tt / 0.30) ** 2 * 0.35
    y[:ln] += riser
    # 폭발 '쾅!' (0.30s 부터)
    st = int(0.30 * SR)
    ln2 = int(0.95 * SR)
    tt = np.arange(ln2) / SR
    sub_hz = 38.0 + 150.0 * np.exp(-tt * 11.0)
    sub = np.sin(2 * np.pi * np.cumsum(sub_hz) / SR) * np.exp(-tt * 3.6) * 1.0
    crack = bandpass(rng.standard_normal(ln2), 60, 4800) * np.exp(-tt * 9.0) * 0.85
    shimmer = bandpass(rng.standard_normal(ln2), 2500, 9000) * np.exp(-tt * 5.0) * 0.28
    boom = sub + crack + shimmer
    e = min(n, st + ln2)
    y[st:e] += boom[:e - st]
    write_wav('ult_boom.wav', np.tanh(y * 1.2), 0.92)


def make_finish_fanfare():
    dur = 2.4
    n = int(SR * dur)
    y = np.zeros(n)

    def brass(freq, t0, length, amp=0.5):
        ln = int(length * SR)
        st = int(t0 * SR)
        tt = np.arange(ln) / SR
        vib = 1.0 + 0.004 * np.sin(2 * np.pi * 5.5 * tt)
        ph = 2 * np.pi * np.cumsum(freq * vib) / SR
        tone = np.zeros(ln)
        for h, a in ((1, 1.0), (2, 0.55), (3, 0.32), (4, 0.18), (5, 0.1)):
            tone += np.sin(ph * h) * a
        env = np.minimum(tt / 0.02, 1.0) * np.where(tt > length - 0.08, np.maximum(0.0, (length - tt) / 0.08), 1.0)
        env *= 0.75 + 0.25 * np.exp(-tt * 2.2)
        e = min(n, st + ln)
        y[st:e] += (tone * env * amp)[:e - st]

    # 팡파레: 솔-도-미-솔(높은) 도—— (G4 C5 E5 G5 C6)
    notes = [(392.0, 0.00, 0.16), (523.25, 0.15, 0.16), (659.25, 0.30, 0.16), (783.99, 0.45, 0.18), (1046.5, 0.64, 1.5)]
    for f, t0, ln in notes:
        brass(f, t0, ln, 0.42)
        brass(f * 0.5, t0, ln, 0.22)
    # 심벌
    st = int(0.64 * SR)
    ln = int(1.6 * SR)
    tt = np.arange(ln) / SR
    cym = bandpass(rng.standard_normal(ln), 3500, 12000) * np.exp(-tt * 2.8) * 0.42
    e = min(n, st + ln)
    y[st:e] += cym[:e - st]
    write_wav('finish_fanfare.wav', np.tanh(y * 1.15), 0.88)


def main():
    os.makedirs(OUT, exist_ok=True)
    make_hoof_loop()
    make_crowd_loop()
    make_start_bell()
    make_ult_boom()
    make_finish_fanfare()


if __name__ == '__main__':
    main()
