#!/usr/bin/env python3
"""냥무라비 벽력일섬 컷신 v2 빌드 스크립트.

소스(AI 생성 키프레임/모션 클립: assets_v2/src/issen_v2/)를 합쳐
  assets_v2/cutscene_nyangmurabi_issen_v2.mp4      (1280x720, 24fps, 3.0s, 사운드 포함)
  assets_v2/cutscene_nyangmurabi_issen_v2_540p.mp4 (960x540, <600KB 목표)
  assets_v2/nyangmurabi_issen_v2_sheet.jpg         (검수 컨택트 시트)

타임라인 (24fps, 72프레임 = 3.000s):
  f00-f28  0.000-1.208s  극한의 정적: 낮은 발도 자세 + 느린 푸시인 (clip_stand)
  f29-f30  1.208-1.292s  삿갓 아래 눈 번쩍 (v2_eyes 합성 글로우)
  f31-f34  1.292-1.458s  화이트/골드 플래시 + 화면 가로지르는 지그재그 번개 단 1줄기 + 충격파
  f35-f46  1.458-1.917s  먼 트랙 반대편, 등 돌린 착지 (clip_land) - 잔류 번개/수증기
  f47-f71  1.917-2.958s  클로즈 백뷰 납도 (clip_sheath) - 2.2s경 찰칵! + 빗줄기 후두둑(합성)
"""
import subprocess, sys, os, shutil
from pathlib import Path
import numpy as np
import cv2

ROOT = Path(__file__).resolve().parents[1] / "assets_v2"
SRC = ROOT / "src" / "issen_v2"
BUILD = SRC / "build"
FR_DIR = BUILD / "frames"
W, H, FPS = 1280, 720, 24
NFRAMES = 72
SR = 48000

OUT_720 = ROOT / "cutscene_nyangmurabi_issen_v2.mp4"
OUT_540 = ROOT / "cutscene_nyangmurabi_issen_v2_540p.mp4"
OUT_SHEET = ROOT / "nyangmurabi_issen_v2_sheet.jpg"

rng = np.random.default_rng(20261226)


# ----------------------------------------------------------------------------
# helpers
# ----------------------------------------------------------------------------
def decode_range(path, a, b):
    """decode frames a..b (inclusive) of mp4 as list of uint8 (720,1280,3) RGB"""
    raw = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-vf", f"select='between(n\\,{a}\\,{b})'",
         "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
        capture_output=True, check=True).stdout
    arr = np.frombuffer(raw, np.uint8)
    n = arr.size // (W * H * 3)
    return [arr[i * W * H * 3:(i + 1) * W * H * 3].reshape(H, W, 3).copy() for i in range(n)]


def load_png(path):
    im = cv2.imread(str(path), cv2.IMREAD_COLOR)
    im = cv2.cvtColor(im, cv2.COLOR_BGR2RGB)
    return cv2.resize(im, (W, H), interpolation=cv2.INTER_AREA).astype(np.float32)


def grayscale(a):
    return cv2.cvtColor(a.astype(np.uint8), cv2.COLOR_RGB2GRAY)


def estimate_zoom(src8, dst8):
    """affine(scale,rot,trans) mapping src -> dst with ORB+RANSAC"""
    orb = cv2.ORB_create(4000)
    k1, d1 = orb.detectAndCompute(grayscale(src8), None)
    k2, d2 = orb.detectAndCompute(grayscale(dst8), None)
    m = cv2.BFMatcher(cv2.NORM_HAMMING, crossCheck=True).match(d1, d2)
    p1 = np.float32([k1[i.queryIdx].pt for i in m])
    p2 = np.float32([k2[i.trainIdx].pt for i in m])
    M, inl = cv2.estimateAffinePartial2D(p1, p2, method=cv2.RANSAC, ransacReprojThreshold=2.0)
    return M


def warp(img, M, border=cv2.BORDER_REFLECT):
    return cv2.warpAffine(img, M.astype(np.float32), (W, H), flags=cv2.INTER_LINEAR, borderMode=border)


def zoom_mat(s, cx=W / 2, cy=H / 2, tx=0.0, ty=0.0):
    """scale about (cx,cy) then translate"""
    return np.array([[s, 0, cx - s * cx + tx], [0, s, cy - s * cy + ty]], np.float32)


def blur(a, sig):
    if sig <= 0:
        return a
    return cv2.GaussianBlur(a, (0, 0), sig)


def screen(base, add):
    """screen blend for float 0..255"""
    return 255.0 - (255.0 - np.clip(base, 0, 255)) * (1.0 - np.clip(add, 0, 255) / 255.0)


def smoothstep(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


# ----------------------------------------------------------------------------
# lightning bolt geometry
# ----------------------------------------------------------------------------
P0 = np.array([18.0, 706.0])
P1 = np.array([1262.0, 20.0])


def zigzag_path(p0, p1, n_seg, amp, rng, alternate=True, taper=True):
    p0 = np.asarray(p0, float); p1 = np.asarray(p1, float)
    d = p1 - p0
    L = np.hypot(*d)
    u = d / L
    nrm = np.array([-u[1], u[0]])
    pts = [p0.copy()]
    sign = rng.choice([-1.0, 1.0])
    for i in range(1, n_seg):
        t = i / n_seg
        base = p0 + d * t
        a = amp * (np.sin(np.pi * t) ** 0.6 if taper else 1.0)
        if alternate:
            sign = -sign if rng.random() < 0.85 else sign
            off = sign * rng.uniform(0.55, 1.0) * a
        else:
            off = rng.uniform(-1, 1) * a
        pts.append(base + nrm * off)
    pts.append(p1.copy())
    return np.array(pts)


def polyline_points(path, pts_per_seg=10):
    out = []
    for a, b in zip(path[:-1], path[1:]):
        for k in range(pts_per_seg):
            out.append(a + (b - a) * (k / pts_per_seg))
    out.append(path[-1])
    return np.array(out)


def make_bolt(seed):
    r = np.random.default_rng(seed)
    main = zigzag_path(P0, P1, 11, 46, r, alternate=True)
    # micro electrical jitter along the polyline
    dense = polyline_points(main, 9)
    d = P1 - P0
    u = d / np.hypot(*d)
    nrm = np.array([-u[1], u[0]])
    jit = r.normal(0, 3.2, size=(len(dense), 1)) * nrm[None, :]
    dense = dense + jit
    distinct = []
    for a, b in zip(dense[:-1], dense[1:]):
        if np.hypot(*(b - a)) > 1.2:
            distinct.append(a)
    distinct.append(dense[-1])
    main_dense = np.array(distinct)

    forks = []
    # side branches from a few main vertices
    n_main = len(main)
    for idx, ang, length in [(2, -38, 150), (4, 34, 120), (6, -30, 165), (8, 40, 130), (9, -34, 95)]:
        v = main[idx]
        base_dir = np.degrees(np.arctan2(u[1], u[0])) + ang + r.uniform(-8, 8)
        rad = np.radians(base_dir)
        end = v + np.array([np.cos(rad), np.sin(rad)]) * length
        fp = zigzag_path(v, end, 5, 13, r, alternate=True)
        fd = polyline_points(fp, 5)
        forks.append(fd)
    return main_dense, forks


def energy_map(paths, weights, thickness, H_=H, W_=W):
    m = np.zeros((H_, W_), np.float32)
    for path, w, th in zip(paths, weights, thickness):
        layer = np.zeros((H_, W_), np.float32)
        cv2.polylines(layer, [np.round(path * 8).astype(np.int32)], False, 1.0, thickness=th, lineType=cv2.LINE_AA, shift=3)
        m += layer * w
    return m


def bolt_rgb(main, forks, scale=1.0, glow=1.0, core_boost=1.0):
    """render additive RGB image (float 0..255) of the bolt from energy layers"""
    paths = [main] + forks
    weights = [1.0] + [0.55] * len(forks)
    th_main = [max(1, int(round(9 * scale)))] + [max(1, int(round(4.5 * scale)))] * len(forks)
    E = energy_map(paths, weights, th_main)
    # thinner/brighter white core
    core = energy_map(paths, [1.0] + [0.6] * len(forks), [max(1, int(round(4.5 * scale)))] + [max(1, int(round(2.5 * scale)))] * len(forks))
    e1 = blur(E, 1.6 * scale)
    e2 = blur(E, 7 * scale)
    e3 = blur(E, 20 * scale)
    e4 = blur(E, 52 * scale) * 1.15
    c0 = blur(core, 0.7)
    R = 255 * (1.25 * c0 + 1.0 * e1 * core_boost + 1.05 * e2 + 0.98 * e3 * glow + 0.85 * e4 * glow)
    G = 255 * (1.20 * c0 + 1.0 * e1 * core_boost + 0.84 * e2 + 0.58 * e3 * glow + 0.36 * e4 * glow)
    B = 255 * (1.10 * c0 + 0.85 * e1 * core_boost + 0.28 * e2 + 0.09 * e3 * glow + 0.04 * e4 * glow)
    return np.stack([R, G, B], -1)


def draw_ring(img, cx, cy, rx, ry, thick, alpha, color=(255, 238, 200), sigma=5):
    if alpha <= 0 or rx <= 1:
        return img
    m = np.zeros((H, W), np.float32)
    cv2.ellipse(m, (int(round(cx * 8)), int(round(cy * 8))), (int(round(rx * 8)), int(round(ry * 8))), 0, 0, 360, 1.0,
                thickness=max(1, int(round(thick))), lineType=cv2.LINE_AA, shift=3)
    m = blur(m, sigma)
    col = np.array(color, np.float32) / 255.0
    return img + (m * alpha)[..., None] * col[None, None, :] * 255.0


# ----------------------------------------------------------------------------
# sparks / embers
# ----------------------------------------------------------------------------
def make_sparks(seed, n=150, path=None):
    r = np.random.default_rng(seed)
    idx = r.integers(0, len(path), n)
    pos = path[idx] + r.normal(0, 9, size=(n, 2))
    ang = r.uniform(0, 2 * np.pi, n)
    spd = r.uniform(120, 900, n) * r.choice([0.3, 1.0], n, p=[0.6, 0.4])
    vel = np.stack([np.cos(ang), np.sin(ang)], 1) * spd[:, None]
    # bias velocity perpendicular to bolt (spray outward from the streak)
    vel[:, 1] += r.choice([-1, 1], n) * r.uniform(60, 320, n)
    life = r.uniform(0.45, 1.0, n)
    size = r.uniform(1.2, 3.0, n)
    return pos, vel, life, size


def draw_sparks(img, sparks, dt, fade=1.0, intensity=1.0):
    pos, vel, life, size = sparks
    m = np.zeros((H, W), np.float32)
    for i in range(len(pos)):
        a = max(0.0, 1.0 - dt / life[i])
        if a <= 0:
            continue
        x = pos[i, 0] + vel[i, 0] * dt
        y = pos[i, 1] + vel[i, 1] * dt + 420 * dt * dt
        if not (-20 <= x < W + 20 and -20 <= y < H + 20):
            continue
        tail = 0.018 + 0.03 * life[i]
        x2 = pos[i, 0] + vel[i, 0] * max(0, dt - tail)
        y2 = pos[i, 1] + vel[i, 1] * max(0, dt - tail) + 420 * max(0, dt - tail) ** 2
        cv2.line(m, (int(x * 8), int(y * 8)), (int(x2 * 8), int(y2 * 8)), float(a ** 1.5 * intensity),
                 thickness=int(round(size[i] + 1)), lineType=cv2.LINE_AA, shift=3)
    g1 = blur(m, 1.0); g2 = blur(m, 4.0)
    R = 255 * (g1 * 1.3 + g2 * 1.0)
    G = 255 * (g1 * 1.15 + g2 * 0.72)
    B = 255 * (g1 * 0.75 + g2 * 0.22)
    out = img + np.stack([R, G, B], -1) * fade
    return out


# ----------------------------------------------------------------------------
# rain overlay (post-click downpour)
# ----------------------------------------------------------------------------
def make_rain(seed=11):
    r = np.random.default_rng(seed)
    layers = []
    for layer_id, (n, thick, alpha, sig) in enumerate([(260, 1, 0.16, 0.5), (150, 2, 0.22, 0.8), (36, 4, 0.20, 2.0)]):
        layers.append(dict(
            n=n, thick=thick, alpha=alpha, sig=sig,
            x0=r.uniform(-120, W + 120, n), y0=r.uniform(0, H + 200, n),
            speed=r.uniform(1500, 2300, n) * (1.0 - 0.18 * layer_id),
            length=r.uniform(22, 70, n) * (1.0 + 0.5 * layer_id),
        ))
    return layers


def rain_alpha(f):
    # click lands around f54 (t=2.25s); downpour ramps f55 -> f66
    return float(smoothstep((f - 54.5) / 11.0))


RAIN = make_rain()


def add_rain(img, f):
    a = rain_alpha(f)
    if a <= 0:
        return img
    t = f / FPS
    tilt = 0.085
    acc = np.zeros((H, W), np.float32)
    for L in RAIN:
        m = np.zeros((H, W), np.float32)
        ys = (L["y0"] + L["speed"] * t) % (H + 260) - 80
        xs = (L["x0"] + tilt * L["speed"] * t) % (W + 260) - 80
        for x, y, ln in zip(xs, ys, L["length"]):
            x1, y1 = int(x * 8), int(y * 8)
            x2, y2 = int((x + tilt * ln) * 8), int((y - ln) * 8)
            cv2.line(m, (x1, y1), (x2, y2), 1.0, thickness=L["thick"], lineType=cv2.LINE_AA, shift=3)
        m = blur(m, L["sig"])
        acc += m * L["alpha"]
    acc = np.clip(acc, 0, 1) * a
    col = np.array([205, 222, 240], np.float32)
    out = img + acc[..., None] * col[None, None, :] * 1.15
    # slight cool mist lift
    out = out + a * 5.0
    return out


# ----------------------------------------------------------------------------
# build frames
# ----------------------------------------------------------------------------
def build_frames():
    if FR_DIR.exists():
        shutil.rmtree(FR_DIR)
    FR_DIR.mkdir(parents=True, exist_ok=True)

    start_img = load_png(SRC / "v2_start.png")
    eyes_img = load_png(SRC / "v2_eyes.png")

    stand = decode_range(SRC / "clip_stand.mp4", 0, 28)
    print("decoded stand", len(stand))

    count = [0]

    def emit(fr_):
        i = count[0]
        cv2.imwrite(str(FR_DIR / f"f_{i:03d}.png"),
                    cv2.cvtColor(np.clip(fr_, 0, 255).astype(np.uint8), cv2.COLOR_RGB2BGR))
        count[0] += 1
        return i

    # --- 1) standoff f0..f28 -------------------------------------------------
    for i in range(29):
        emit(stand[i].astype(np.float32))

    # --- alignment: eyes keyframe -> stand frame 27 framing ------------------
    M = estimate_zoom(start_img, stand[27].astype(np.float32))
    s0 = float(np.hypot(M[0, 0], M[1, 0]))
    print("stand f27 transform scale=%.4f tx=%.1f ty=%.1f" % (s0, M[0, 2], M[1, 2]))
    # eye positions (v2_eyes 1344x756 -> 1280x720)
    k = W / 1344.0
    eyeL = np.array([557.1, 229.2]) * k
    eyeR = np.array([661.1, 209.1]) * k
    eyeL_w = M[:, :2] @ eyeL + M[:, 2]
    eyeR_w = M[:, :2] @ eyeR + M[:, 2]

    def eyes_layer(f, extra_zoom=1.0, glow=1.0, arcs=True):
        """warped v2_eyes (aligned to end of standoff) + synthetic gold glow at eyes"""
        Mz = zoom_mat(extra_zoom) @ np.vstack([M, [0, 0, 1]])
        base = warp(eyes_img, Mz[:2]).astype(np.float32)
        # baseline lift: the bloom of the glowing eyes
        if glow > 0:
            yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
            for c in (eyeL_w, eyeR_w):
                cx, cy = c * extra_zoom + np.array([W / 2 * (1 - extra_zoom), H / 2 * (1 - extra_zoom)])
                # shifts from extra zoom about center
                cx = (c[0] - W / 2) * extra_zoom + W / 2
                cy = (c[1] - H / 2) * extra_zoom + H / 2
                r2 = (xx - cx) ** 2 + (yy - cy) ** 2
                hot = np.exp(-r2 / (2 * 9.0 ** 2))
                mid = np.exp(-r2 / (2 * 26.0 ** 2))
                wide = np.exp(-r2 / (2 * 70.0 ** 2))
                base[..., 0] += glow * (hot * 235 + mid * 120 + wide * 26)
                base[..., 1] += glow * (hot * 215 + mid * 95 + wide * 18)
                base[..., 2] += glow * (hot * 175 + mid * 45 + wide * 5)
            # soft whole-frame bloom
            base = base + glow * 0.10 * blur(base, 18)
            # tiny electric arcs around the eyes
            if arcs:
                r = np.random.default_rng(100 + f)
                m = np.zeros((H, W), np.float32)
                for c in (eyeL_w, eyeR_w):
                    cx = (c[0] - W / 2) * extra_zoom + W / 2
                    cy = (c[1] - H / 2) * extra_zoom + H / 2
                    for _ in range(2):
                        ang = r.uniform(-np.pi, np.pi)
                        L = r.uniform(18, 40)
                        end = np.array([cx + np.cos(ang) * L, cy + np.sin(ang) * L * 0.6])
                        zp = zigzag_path(np.array([cx, cy]), end, 4, 4.5, r, alternate=True)
                        pth = polyline_points(zp, 4)
                        cv2.polylines(m, [np.round(pth * 8).astype(np.int32)], False, 1.0, thickness=2,
                                      lineType=cv2.LINE_AA, shift=3)
                m = blur(m, 0.8) + blur(m, 3.0) * 0.9
                base[..., 0] += glow * 255 * m * 1.0
                base[..., 1] += glow * 255 * m * 0.80
                base[..., 2] += glow * 255 * m * 0.35
        return np.clip(base, 0, 255)

    # f29: eyes snap open (glow 0.55)
    f29 = eyes_layer(29, extra_zoom=1.006, glow=0.55, arcs=False)
    emit(f29)

    # f30: glimpse brighter, arcs crackle (glow 1.0)
    f30 = eyes_layer(30, extra_zoom=1.018, glow=1.0, arcs=True)
    f30 = f30 * 1.04 + 4
    emit(f30)
    flash = []

    # --- 2) flash + zigzag lightning f31..f34 --------------------------------
    main, forks = make_bolt(7)
    sparks = make_sparks(21, 190, main)
    cx0, cy0 = W * 0.50, H * 0.66  # shockwave centre (character feet)

    # f31: white-gold bloom out of the eyes, bolt full
    base31 = eyes_layer(31, extra_zoom=1.045, glow=1.9, arcs=True)
    b = bolt_rgb(main, forks, scale=1.25, glow=1.0, core_boost=1.3)
    out = base31 * 1.10
    out = screen(out, np.full_like(out, [255, 240, 200]) * 0.42)
    out = screen(out, blur(b, 1.0))
    out = draw_ring(out, cx0, cy0, 150, 46, 16, 0.55, sigma=7)
    flash.append(np.clip(out, 0, 255))

    # f32: peak — screen blown out gold-white, giant streak across whole frame
    base32 = warp(start_img, (zoom_mat(1.12) @ np.vstack([M, [0, 0, 1]]))[:2])
    out = base32 * 1.15
    out = screen(out, np.full_like(out, [255, 238, 190]) * 0.80)
    # motion-blurred bolt
    b2 = bolt_rgb(main, forks, scale=1.5, glow=1.15, core_boost=1.4)
    kern = np.zeros((19, 19), np.float32)
    cv2.line(kern, (0, 18), (18, 0), 1.0, 3)
    kern /= kern.sum()
    b2 = cv2.filter2D(b2, -1, kern) * 0.55 + b2 * 0.75
    out = screen(out, blur(b2, 1.2))
    out = draw_ring(out, cx0, cy0, 330, 105, 20, 0.40, sigma=9)
    out = draw_ring(out, cx0, cy0, 190, 60, 10, 0.25, color=(255, 255, 245), sigma=4)
    flash.append(np.clip(out, 0, 255))

    # f33: afterimage — world snaps back dark, bolt thin & bright, shockwave wide
    base33 = warp(start_img, (zoom_mat(1.10) @ np.vstack([M, [0, 0, 1]]))[:2])
    out = base33 * 0.62 + np.array([38, 26, 8], np.float32)
    b3 = bolt_rgb(main, forks, scale=0.95, glow=0.95, core_boost=1.1)
    out = screen(out, b3 * 0.98)
    out = draw_ring(out, cx0, cy0, 560, 170, 26, 0.30, sigma=12)
    out = draw_ring(out, cx0, cy0, 390, 118, 8, 0.30, color=(255, 250, 235), sigma=5)
    out = draw_sparks(out, sparks, 0.045, intensity=0.9)
    flash.append(np.clip(out, 0, 255))

    # f34: streak breaks into embers and dissolves; shockwave fades
    base34 = warp(start_img, (zoom_mat(1.095) @ np.vstack([M, [0, 0, 1]]))[:2])
    out = base34 * 0.74 + np.array([14, 10, 4], np.float32)
    # fragmented bolt: keep every other micro segment, fading
    dense = main.copy()
    frag_paths = []
    step = 14
    for i in range(0, len(dense) - step, step):
        if (i // step) % 3 != 1:
            frag_paths.append(dense[i:i + step + 1])
    mfr = np.zeros((H, W), np.float32)
    for p in frag_paths:
        cv2.polylines(mfr, [np.round(p * 8).astype(np.int32)], False, 1.0, thickness=7, lineType=cv2.LINE_AA, shift=3)
    e1 = blur(mfr, 1.6); e2 = blur(mfr, 9); e3 = blur(mfr, 26)
    fr = np.stack([255 * (e1 * 1.2 + e2 * 1.0 + e3 * 1.1),
                   255 * (e1 * 1.05 + e2 * 0.78 + e3 * 0.62),
                   255 * (e1 * 0.85 + e2 * 0.30 + e3 * 0.12)], -1)
    out = screen(out, fr * 0.62)
    out = screen(out, np.full_like(out, [255, 190, 90]) * 0.06)  # warm haze lift
    out = draw_ring(out, cx0, cy0, 760, 235, 30, 0.13, sigma=16)
    out = draw_sparks(out, sparks, 0.085, intensity=0.65)
    flash.append(np.clip(out, 0, 255))

    # camera shake baked on flash frames (shift the rendered frame, small)
    for k_i, (dx, dy) in enumerate([(-9, 5), (7, -6), (-4, 3), (2, -1)]):
        Msh = np.array([[1, 0, dx], [0, 1, dy]], np.float32)
        emit(warp(flash[k_i], Msh, border=cv2.BORDER_REPLICATE))
    del flash

    # --- 3a) far landing f35..f46 (clip_land frames 2..13) -------------------
    land = decode_range(SRC / "clip_land.mp4", 2, 13)
    print("decoded land", len(land))
    for k_i, src_i in enumerate(range(len(land))):
        fr_ = land[src_i].astype(np.float32)
        if k_i == 0:
            fr_ = screen(fr_, np.full_like(fr_, [255, 235, 190]) * 0.28)
        elif k_i == 1:
            fr_ = screen(fr_, np.full_like(fr_, [255, 225, 170]) * 0.10)
        emit(fr_)

    # --- 3b) close back-view sheath + click f47..f71 (clip_sheath 11..35) ----
    del stand
    sheath = decode_range(SRC / "clip_sheath.mp4", 11, 35)
    print("decoded sheath", len(sheath))
    for k_i in range(len(sheath)):
        f = count[0]
        fr_ = sheath[k_i].astype(np.float32)
        fr_ = add_rain(fr_, f)
        emit(fr_)

    assert count[0] == NFRAMES, count[0]
    print("wrote", count[0], "frames ->", FR_DIR)


# ----------------------------------------------------------------------------
# audio synthesis (3.000s, 48kHz stereo)
# ----------------------------------------------------------------------------
def bandnoise(n, f_lo, f_hi, r, sr=SR, slope=3.0):
    x = r.standard_normal(n)
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / sr)
    ff = np.maximum(f, 1.0)
    resp = 1.0 / np.sqrt(1 + (f_lo / ff) ** (2 * slope)) / np.sqrt(1 + (ff / f_hi) ** (2 * slope))
    y = np.fft.irfft(X * resp, n)
    return y / (np.std(y) + 1e-9)


def env(t, pts):
    xs = [p[0] for p in pts]; ys = [p[1] for p in pts]
    return np.interp(t, xs, ys, left=ys[0], right=ys[-1])


def build_audio():
    r = np.random.default_rng(777)
    n = int(SR * 3.0)
    t = np.arange(n) / SR
    L = np.zeros(n); R = np.zeros(n)

    # 1) tense standoff ambience: muffled slow-mo rain + low drone
    for ch in (0, 1):
        rr = np.random.default_rng(1000 + ch)
        slow_rain = bandnoise(n, 180, 1400, rr, slope=2.2) * 0.30
        airy = bandnoise(n, 2500, 8000, rr, slope=2.0) * 0.07
        e_slow = env(t, [(0, 0.0), (0.05, 0.9), (0.9, 1.0), (1.19, 1.05), (1.205, 0.0), (3.0, 0.0)])
        wob = 0.85 + 0.15 * np.sin(2 * np.pi * 0.7 * t + ch)
        sig = (slow_rain * e_slow * wob + airy * e_slow * (0.6 + 0.4 * np.sin(2 * np.pi * 1.3 * t)))
        if ch == 0: L += sig
        else: R += sig

    drone = 0.14 * np.sin(2 * np.pi * 49 * t) + 0.08 * np.sin(2 * np.pi * 98 * t + 0.4) + 0.05 * np.sin(2 * np.pi * 147.5 * t)
    e_drone = env(t, [(0, 0.0), (0.15, 0.7), (1.15, 1.0), (1.205, 0.0), (1.47, 0.0), (1.6, 0.25), (2.2, 0.12), (2.3, 0.0), (3, 0.0)])
    L += drone * e_drone; R += drone * e_drone

    # heartbeat thumps (tension)
    for bt, amp in [(0.22, 0.55), (0.66, 0.72), (0.95, 0.90)]:
        for dt_, a_ in [(0.0, 1.0), (0.11, 0.7)]:
            tt = bt + dt_
            i0 = int(tt * SR); m = int(0.16 * SR)
            seg = np.arange(m) / SR
            w = np.sin(2 * np.pi * (58 - 80 * seg) * seg) * np.exp(-seg / 0.035) * amp * a_
            L[i0:i0 + m] += w * 0.5; R[i0:i0 + m] += w * 0.5

    # riser 0.82 -> 1.208 : rising sweep + noise
    i0 = int(0.80 * SR); i1 = int(1.208 * SR); m = i1 - i0
    seg = np.arange(m) / m
    sweep_f = 240 * (7.5 ** seg)
    ph = 2 * np.pi * np.cumsum(sweep_f) / SR
    riser = (np.sin(ph) * 0.075 + bandnoise(m, 900, 7000, np.random.default_rng(5)) * 0.12) * (seg ** 2.2)
    L[i0:i1] += riser * 0.8; R[i0:i1] += riser * 0.8

    # 2) eye flash tick at 1.208s
    i0 = int(1.208 * SR); m = int(0.05 * SR); seg = np.arange(m) / SR
    tick = (bandnoise(m, 3000, 11000, np.random.default_rng(6)) * np.exp(-seg / 0.014) * 0.22
            + np.sin(2 * np.pi * 5200 * seg) * np.exp(-seg / 0.02) * 0.07)
    L[i0:i0 + m] += tick; R[i0:i0 + m] += tick

    # 3) THE SLASH: thunder crack + boom + crackle + whoosh 1.255 .. 1.462
    i0 = int(1.250 * SR); i1 = int(1.4700 * SR); m = i1 - i0
    tt = np.arange(m) / SR
    for ch, seed in ((0, 300), (1, 400)):
        rr = np.random.default_rng(seed)
        snap = bandnoise(m, 1500, 13000, rr) * np.exp(-tt / 0.030) * 0.55
        body = bandnoise(m, 120, 1500, rr, slope=2.0) * np.exp(-tt / 0.075) * 0.60
        rumble = bandnoise(m, 25, 180, rr, slope=2.0) * np.exp(-tt / 0.16) * 0.55
        # electric crackle bursts
        am = np.zeros(m)
        rr2 = np.random.default_rng(seed + 7)
        for bt in rr2.uniform(0.0, 0.17, 26):
            k = rr2.uniform(0.004, 0.014)
            b0 = int(bt * SR); b1 = min(m, b0 + int(k * SR))
            if b0 >= m: continue
            envb = np.exp(-np.arange(b1 - b0) / SR / (k * 0.4))
            am[b0:b1] = np.maximum(am[b0:b1], envb * rr2.uniform(0.35, 1.0))
        crackle = bandnoise(m, 2200, 9000, rr2) * am * np.exp(-tt / 0.11) * 0.42
        # whoosh of the dash
        wseg = np.exp(-((tt - 0.045) / 0.042) ** 2)
        whoosh = bandnoise(m, 350, 3200, rr, slope=1.8) * wseg * 0.45
        boom = np.sin(2 * np.pi * (58 * np.exp(-tt * 2.2) + 28) * tt) * np.exp(-tt / 0.11) * 0.55
        sig = (snap + body + rumble + crackle + whoosh + boom) * 2.25
        if ch == 0: L[i0:i1] += sig
        else: R[i0:i1] += sig
    # hard cut at 1.462 with 12ms fade to silence
    fade_i0 = int(1.440 * SR); fade_i1 = int(1.462 * SR)
    fenv = np.ones(n); fenv[fade_i0:fade_i1] = np.linspace(1, 0, fade_i1 - fade_i0); fenv[fade_i1:int(1.47*SR)+1] = 0
    # only apply cut within the flash window (1.20..1.475)
    cutmask = np.ones(n); cutmask[int(1.20 * SR):int(1.475 * SR)] = fenv[int(1.20 * SR):int(1.475 * SR)]
    L *= cutmask; R *= cutmask

    # 4) landing: ringing ear + thin air (1.466 .. 2.30)
    e_ring = env(t, [(1.466, 0.0), (1.50, 1.0), (1.80, 0.7), (2.15, 0.35), (2.32, 0.0)])
    ring = (np.sin(2 * np.pi * 6100 * t) * 0.014 + np.sin(2 * np.pi * 8300 * t) * 0.008) * e_ring
    L += ring; R += ring * 0.9
    e_air = env(t, [(1.466, 0.0), (1.52, 1.0), (2.2, 1.0), (2.36, 0.0)])
    for ch in (0, 1):
        rr = np.random.default_rng(500 + ch)
        air = bandnoise(n, 150, 700, rr, slope=2.0) * 0.035 * e_air
        if ch == 0: L += air
        else: R += air
    # residual sizzle fading
    i0 = int(1.466 * SR); m = int(0.45 * SR); seg = np.arange(m) / SR
    siz = bandnoise(m, 3000, 9000, np.random.default_rng(8)) * np.exp(-seg / 0.13) * 0.05
    L[i0:i0 + m] += siz; R[i0:i0 + m] += siz

    # 5) 찰칵! sheath click at 2.245s (two-part: scrape 2.222 + click 2.245)
    def add_click(sig, at, gain=1.0):
        i0 = int(at * SR); m = min(len(sig), n - i0)
        L[i0:i0 + m] += sig[:m] * gain; R[i0:i0 + m] += sig[:m] * gain
    m1 = int(0.045 * SR); s1 = np.arange(m1) / SR
    scrape = bandnoise(m1, 3200, 10500, np.random.default_rng(9)) * (np.exp(-s1 / 0.010) * 0.30)
    add_click(scrape, 2.212, 1.9)
    m2 = int(0.30 * SR); s2 = np.arange(m2) / SR
    click = (bandnoise(m2, 1300, 6500, np.random.default_rng(10)) * np.exp(-s2 / 0.008) * 0.75
             + np.sin(2 * np.pi * 2400 * s2) * np.exp(-s2 / 0.012) * 0.35
             + np.sin(2 * np.pi * 1280 * s2) * np.exp(-s2 / 0.045) * 0.22
             + np.sin(2 * np.pi * 1960 * s2) * np.exp(-s2 / 0.030) * 0.12
             + np.sin(2 * np.pi * 110 * s2) * np.exp(-s2 / 0.030) * 0.35)
    add_click(click, 2.240, 2.3)
    # tiny sparkle after click
    m3 = int(0.12 * SR); s3 = np.arange(m3) / SR
    r3 = np.random.default_rng(12)
    spk = np.zeros(m3)
    for st in r3.uniform(0.0, 0.07, 8):
        k0 = int(st * SR); k1 = min(m3, k0 + int(0.012 * SR))
        spk[k0:k1] += np.sin(2 * np.pi * r3.uniform(4500, 9500) * np.arange(k1 - k0) / SR) * np.exp(-np.arange(k1 - k0) / SR / 0.003) * 0.10
    add_click(spk, 2.262, 1.8)

    # 6) downpour 후두둑 from 2.27 -> 3.0
    e_rain = env(t, [(0, 0.0), (2.262, 0.0), (2.30, 0.25), (2.42, 0.75), (2.60, 1.0), (2.94, 0.95), (3.0, 0.0)])
    for ch in (0, 1):
        rr = np.random.default_rng(600 + ch)
        pour = bandnoise(n, 350, 7500, rr, slope=1.8) * 0.36
        low = bandnoise(n, 40, 220, rr, slope=2.0) * 0.14
        mod = 0.9 + 0.1 * np.sin(2 * np.pi * 0.9 * t + ch * 1.3)
        sig = (pour + low) * e_rain * mod
        if ch == 0: L += sig
        else: R += sig
    # droplet ticks at the start of the pour
    r4 = np.random.default_rng(14)
    for at in r4.uniform(2.28, 2.62, 16):
        i0 = int(at * SR); m = int(0.03 * SR); seg = np.arange(m) / SR
        f0 = r4.uniform(900, 2600)
        d = np.sin(2 * np.pi * f0 * seg * (1 - 0.4 * seg / 0.03)) * np.exp(-seg / 0.004) * 0.10
        pan = r4.uniform(0.2, 0.8)
        L[i0:i0 + m] += d * (1 - pan) * 2; R[i0:i0 + m] += d * pan * 2

    st = np.stack([L, R], 1)
    # soft limiter
    peak = np.max(np.abs(st))
    st = np.tanh(st * 1.05 / max(1.0, peak * 0.95)) * 0.92
    # master fade tail
    tail = int(0.035 * SR)
    st[-tail:] *= np.linspace(1, 0, tail)[:, None]
    wav = BUILD / "issen_v2_audio.wav"
    import wave
    pcm = (np.clip(st, -1, 1) * 32767).astype(np.int16)
    with wave.open(str(wav), "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("audio ->", wav, "peak", round(float(np.max(np.abs(st))), 3))
    return wav


# ----------------------------------------------------------------------------
# encode + sheet
# ----------------------------------------------------------------------------
def encode(wav):
    pattern = str(FR_DIR / "f_%03d.png")
    # 720p original
    subprocess.run([
        "ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-i", pattern, "-i", str(wav),
        "-c:v", "libx264", "-preset", "slow", "-crf", "15", "-pix_fmt", "yuv420p",
        "-profile:v", "high", "-level", "4.0", "-movflags", "+faststart",
        "-c:a", "aac", "-b:a", "160k", "-ar", "48000", "-ac", "2",
        "-t", "3.0", "-r", str(FPS), str(OUT_720)], check=True)
    # 540p compressed (<600KB target): 2-pass
    passlog = BUILD / "x264_2pass"
    common = ["ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-i", pattern,
              "-vf", "scale=960:540:flags=lanczos", "-c:v", "libx264", "-preset", "slow",
              "-b:v", "1320k", "-maxrate", "2200k", "-bufsize", "2640k", "-pix_fmt", "yuv420p",
              "-profile:v", "main", "-level", "3.1", "-passlogfile", str(passlog)]
    subprocess.run(common + ["-pass", "1", "-an", "-f", "mp4", "/dev/null"], check=True)
    subprocess.run(common + ["-pass", "2", "-movflags", "+faststart",
                             "-c:a", "aac", "-b:a", "96k", "-ar", "48000", "-ac", "2",
                             "-t", "3.0", "-r", str(FPS), str(OUT_540)], check=True)
    for p in BUILD.glob("x264_2pass*"):
        p.unlink()
    print("encoded", OUT_720.stat().st_size, OUT_540.stat().st_size)


def make_sheet():
    from PIL import Image, ImageDraw, ImageFont
    picks_f = [2, 13, 24, 28, 29, 31, 32, 33, 34, 39, 55, 68]
    picks = [(i + 0.5) / FPS for i in picks_f]
    labels = ["#1 정적 0.10s", "#2 정적 0.56s", "#3 정적 1.02s", "#4 정적 1.19s",
              "#5 눈 번쩍 1.23s", "#6 일섬 1.31s", "#7 일섬 1.35s", "#8 잔상 1.40s",
              "#9 소멸 1.44s", "#10 착지 1.65s", "#11 납도 2.31s", "#12 후두둑 2.85s"]
    tmp = BUILD / "sheet_src"; tmp.mkdir(exist_ok=True)
    for i, fidx in enumerate(picks_f):
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", str(OUT_720), "-vf", f"select=eq(n\\,{fidx})",
                        "-frames:v", "1", str(tmp / f"s_{i:02d}.png")], check=True)
    FW, FH = 640, 360
    PAD, HEADER, LABEL, COLS, ROWS = 10, 78, 36, 4, 3
    f_head = ImageFont.truetype(str(ROOT.parent / "assets" / "fonts" / "Jua-Regular.ttf"), 34)
    f_lab = ImageFont.truetype(str(ROOT.parent / "assets" / "fonts" / "Jua-Regular.ttf"), 22)
    Wt = COLS * FW + (COLS + 1) * PAD
    Ht = PAD + HEADER + ROWS * (FH + LABEL + PAD) + PAD
    sheet = Image.new("RGB", (Wt, Ht), (18, 20, 28))
    d = ImageDraw.Draw(sheet)
    d.rectangle([PAD, PAD, Wt - PAD, PAD + HEADER - 8], fill=(219, 58, 48))
    d.text((PAD + 16, PAD + 14), "냥무라비 벽력일섬 v2 (cutscene_nyangmurabi_issen_v2.mp4, 3.00초, 1280x720, 540p 압축 960x540)",
           font=f_head, fill=(255, 255, 255))
    y = PAD + HEADER
    for i in range(12):
        c, r = i % COLS, i // COLS
        x = PAD + c * (FW + PAD)
        yy = y + r * (FH + LABEL + PAD)
        im = Image.open(tmp / f"s_{i:02d}.png").convert("RGB").resize((FW, FH), Image.LANCZOS)
        sheet.paste(im, (x, yy))
        d.text((x + 8, yy + FH + 4), labels[i], font=f_lab, fill=(235, 232, 190))
    sheet.save(OUT_SHEET, "JPEG", quality=88, optimize=True)
    shutil.rmtree(tmp)
    print("sheet ->", OUT_SHEET, sheet.size, OUT_SHEET.stat().st_size)


if __name__ == "__main__":
    BUILD.mkdir(parents=True, exist_ok=True)
    steps = sys.argv[1:] or ["frames", "audio", "encode", "sheet"]
    if "frames" in steps:
        build_frames()
    if "audio" in steps:
        build_audio()
    if "encode" in steps:
        encode(BUILD / "issen_v2_audio.wav")
    if "sheet" in steps:
        make_sheet()
