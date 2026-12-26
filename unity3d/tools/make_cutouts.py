#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
헤이루저 캐릭터 PNG → 3D 빌보드용 누끼(투명 배경) PNG 생성
================================================================
입력 : projects/hey_loser/assets_v2/chars/{id}.png   (1024×1024 RGB, 밝은 회색 스튜디오 배경)
출력 : projects/hey_loser_unity/Assets/HeyLoser/Art/Characters/{id}.png    (원본 그대로 복사)
       projects/hey_loser_unity/Assets/HeyLoser/Art/Characters/{id}_cutout.png (1024×1024 RGBA, 배경 투명)

방법
  1) 밝고 채도 낮은 "회색 배경 후보" 픽셀을 찾는다 (밝기 > 100, 채도 < 0.20).
  2) 이미지 테두리에서 시작해 후보 픽셀만 따라가는 flood fill → 배경 마스크.
     (캐릭터 내부의 밝은 부위는 테두리와 이어지지 않으면 배경으로 먹히지 않는다)
  3) 마스크 가장자리에 가우시안 블러(1.2px) → 부드러운 알파(계단 현상 제거).
  4) 캐릭터 하단(발) 기준선을 통일하고 가로 중앙 정렬 → 빌보드가 같은 크기로 서게 한다.
"""
import os
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))  # = /workspace
SRC_DIR = os.path.join(ROOT, 'projects', 'hey_loser', 'assets_v2', 'chars')
DST_DIR = os.path.join(ROOT, 'projects', 'hey_loser_unity', 'Assets', 'HeyLoser', 'Art', 'Characters')

IDS = ['dabi', 'nyangmurabi', 'sittungba', 'ramjwi', 'geobukking', 'cheezepang', 'capybaratte', 'penguin']


def flood_background(rgb: np.ndarray, lum_min=120.0, sat_max=0.13, blue_tint_min=4.0) -> np.ndarray:
    """테두리에서 번지는 '푸르스름한 밝은 회색 스튜디오 배경'만 제거한다.

    원본 8장을 픽셀 분석해 보면 배경은 B채널이 R채널보다 +8~13 밝은 푸른 회색이다
    (예: [199, 203, 208]). 반면 흰 털·번호표·배는 중성/따뜻한 흰색(B-R ≤ 2)이라
    그대로 남는다. 즉 후보 = 밝은 중성 회색 + B-R ≥ 4.
    """
    h, w, _ = rgb.shape
    a = rgb.astype(np.float32)
    mx = a.max(axis=2)
    mn = a.min(axis=2)
    sat = np.where(mx > 1e-5, (mx - mn) / np.maximum(mx, 1e-5), 0.0)
    lum = a.mean(axis=2)
    br = a[:, :, 2] - a[:, :, 0]

    cand = (sat < sat_max) & (br >= blue_tint_min) & (lum >= lum_min)

    visited = np.zeros((h, w), dtype=bool)
    dq = deque()
    for x in range(w):
        for y in (0, h - 1):
            if cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if cand[y, x] and not visited[y, x]:
                visited[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and cand[ny, nx]:
                visited[ny, nx] = True
                dq.append((ny, nx))
    return visited


def alpha_from_rembg(im: Image.Image) -> np.ndarray | None:
    """rembg(u2netp) 가 설치돼 있으면 신경망 누끼 마스크를 사용한다 (권장 · 최고 품질).

    설치:  pip install rembg onnxruntime   (모델 u2netp.onnx 약 4.6MB 자동 다운로드)
    """
    try:
        from rembg import remove, new_session  # type: ignore
    except Exception:
        return None
    try:
        session = new_session('u2netp')
        cut = remove(im, session=session)
        return np.asarray(cut.convert('RGBA'))[:, :, 3].astype(np.float32) / 255.0
    except Exception as exc:  # pragma: no cover
        print('  [warn] rembg 실패 → 규칙 기반 flood-fill 로 대체:', exc)
        return None


def make_cutout(cid: str):
    src = os.path.join(SRC_DIR, cid + '.png')
    im = Image.open(src).convert('RGB')
    rgb = np.asarray(im)
    alpha = None
    if not os.environ.get('HEYLOSER_NO_REMBG'):
        alpha = alpha_from_rembg(im)
    if alpha is None:
        bg = flood_background(rgb)
        fg = (~bg).astype(np.float32)
        alpha_img = Image.fromarray((fg * 255).astype(np.uint8), mode='L').filter(ImageFilter.GaussianBlur(1.1))
        alpha = np.clip((np.asarray(alpha_img).astype(np.float32) / 255.0 - 0.15) / 0.7, 0.0, 1.0)

    out = np.dstack([rgb, (alpha * 255).astype(np.uint8)])
    cut = Image.fromarray(out, mode='RGBA')

    # 바운딩 박스 → 발 기준선 통일 + 가로 중앙 정렬 (1024×1024)
    ys, xs = np.where(alpha > 0.5)
    x0, x1 = xs.min(), xs.max()
    y0, y1 = ys.min(), ys.max()
    bw, bh = x1 - x0 + 1, y1 - y0 + 1
    scale = min(1.0, 940.0 / max(bw, bh))
    nw, nh = max(1, int(round(bw * scale))), max(1, int(round(bh * scale)))
    crop = cut.crop((x0, y0, x1 + 1, y1 + 1)).resize((nw, nh), Image.LANCZOS)
    canvas = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
    px = (1024 - nw) // 2
    py = 1024 - 14 - nh          # 발이 바닥(1024)에서 14px 위에 오도록 통일
    canvas.paste(crop, (px, py), crop)
    dst = os.path.join(DST_DIR, cid + '_cutout.png')
    canvas.save(dst, optimize=True)
    return dst, bw, bh, nw, nh


def main():
    os.makedirs(DST_DIR, exist_ok=True)
    for cid in IDS:
        dst, bw, bh, nw, nh = make_cutout(cid)
        print(f'{cid:<12} bbox {bw}x{bh} → {nw}x{nh}  {os.path.getsize(dst) // 1024} KB  {dst}')


if __name__ == '__main__':
    main()
