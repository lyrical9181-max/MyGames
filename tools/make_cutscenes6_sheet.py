"""Build assets_v2/cutscenes_6_sheet.jpg — 6 new cutscenes, 8 frames each (from 720p originals)."""
import subprocess
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "assets_v2"
TMP = ROOT / "src" / "v2_check" / "sheet6"
TMP.mkdir(parents=True, exist_ok=True)
FW, FH = 480, 270
PAD = 8
HEADER = 46
LABEL = 24
COLS = 4

SECTIONS = [
    ("sittungba", "3번 시뚱바 / 떼굴떼굴 볼링공 폭주 (3.00초, 1280x720, 540p 960x540 <550KB)"),
    ("ramjwi", "4번 람쥐썬더 / 번개 구름 서핑 (3.00초)"),
    ("geobukking", "5번 거북킹 / 쌍로켓 수평 질주 (3.00초)"),
    ("cheezepang", "6번 치즈팡 / 새벽 세 시 우다다 (3.00초)"),
    ("capybaratte", "7번 카피바라떼 / 황금 귤 파도 서핑 (3.00초)"),
    ("penguin", "8번 펭귄총사 / 배 슬라이딩 (3.00초)"),
]
f_head = ImageFont.truetype(str(ROOT.parent / "assets" / "fonts" / "Jua-Regular.ttf"), 28)
f_lab = ImageFont.truetype(str(ROOT.parent / "assets" / "fonts" / "BarlowCondensed-Bold.ttf"), 20)

W = COLS * FW + (COLS + 1) * PAD
sec_h = HEADER + 2 * (FH + LABEL + PAD) + PAD
H = len(SECTIONS) * (sec_h + PAD) + PAD
sheet = Image.new("RGB", (W, H), (18, 20, 28))
d = ImageDraw.Draw(sheet)
y = PAD
for key, title in SECTIONS:
    src = ROOT / f"cutscene_{key}.mp4"
    d.rectangle([PAD, y, W - PAD, y + HEADER - 6], fill=(219, 58, 48))
    d.text((PAD + 12, y + 6), title, font=f_head, fill=(255, 255, 255))
    y += HEADER
    for i in range(8):
        t = 0.05 + i * 0.40
        out = TMP / f"{key}_{i}.png"
        if not out.exists():
            subprocess.run(["ffmpeg", "-y", "-v", "error", "-ss", f"{t:.2f}", "-i", str(src),
                            "-frames:v", "1", "-vf", "scale=960:540", str(out)], check=True)
        c, r = i % COLS, i // COLS
        x = PAD + c * (FW + PAD)
        yy = y + r * (FH + LABEL + PAD)
        im = Image.open(out).convert("RGB").resize((FW, FH), Image.LANCZOS)
        sheet.paste(im, (x, yy))
        d.text((x + 6, yy + FH + 1), f"#{i+1}  t={t:.2f}s", font=f_lab, fill=(230, 230, 235))
    y += 2 * (FH + LABEL + PAD) + PAD

out = ROOT / "cutscenes_6_sheet.jpg"
sheet.save(out, "JPEG", quality=86, optimize=True)
print("saved", out, sheet.size, out.stat().st_size)
