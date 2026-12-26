"""Build assets_v2/cutscenes_sheet.jpg — contact sheet (8 frames per cutscene) for the two v2 cutscenes."""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "assets_v2"
FR = ROOT / "src" / "frames"
FW, FH = 640, 360
PAD = 10
HEADER = 78
LABEL = 34
COLS = 4

SECTIONS = [
    ("cutscene_dabi_fly", "1번 다비 / 헬리콥터 귀 이륙 (cutscene_dabi_fly.mp4, 3.03초, 원본 1280x720, 540p 압축 960x540)"),
    ("cutscene_nyangmurabi_issen", "2번 냥무라비 / 일섬 (cutscene_nyangmurabi_issen.mp4, 3.03초, 원본 1280x720, 540p 압축 960x540)"),
]

f_head = ImageFont.truetype(str(ROOT.parents[0] / "assets" / "fonts" / "Jua-Regular.ttf"), 40)
f_lab = ImageFont.truetype(str(ROOT.parents[0] / "assets" / "fonts" / "BarlowCondensed-Bold.ttf"), 28)

W = COLS * FW + (COLS + 1) * PAD
sec_h = HEADER + 2 * (FH + LABEL + PAD) + PAD
H = len(SECTIONS) * (sec_h + PAD) + PAD
sheet = Image.new("RGB", (W, H), (18, 20, 28))
d = ImageDraw.Draw(sheet)

y = PAD
for key, title in SECTIONS:
    d.rectangle([PAD, y, W - PAD, y + HEADER - 8], fill=(219, 58, 48))
    d.text((PAD + 16, y + 12), title, font=f_head, fill=(255, 255, 255))
    y += HEADER
    for i in range(8):
        c, r = i % COLS, i // COLS
        x = PAD + c * (FW + PAD)
        yy = y + r * (FH + LABEL + PAD)
        im = Image.open(FR / f"{key}_{i}.jpg").convert("RGB").resize((FW, FH), Image.LANCZOS)
        sheet.paste(im, (x, yy))
        t = round(0.05 + i * 0.42, 2)
        d.text((x + 8, yy + FH + 2), f"#{i+1}  t={min(t, 2.9):.2f}s", font=f_lab, fill=(230, 230, 235))
    y += 2 * (FH + LABEL + PAD) + PAD

out = ROOT / "cutscenes_sheet.jpg"
sheet.save(out, "JPEG", quality=88, optimize=True)
print("saved", out, sheet.size, out.stat().st_size)
