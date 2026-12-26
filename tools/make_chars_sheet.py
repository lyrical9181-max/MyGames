"""Build assets_v2/chars_sheet.jpg — 4x2 grid of the 8 v2 characters with name/number labels."""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "assets_v2"
CHARS = [
    ("dabi", "1", "다비", "Dabi", "비글 / 헬리콥터 귀"),
    ("nyangmurabi", "2", "냥무라비", "Nyangmurabi", "삿갓 사무라이 / 일섬"),
    ("sittungba", "3", "시뚱바", "Sittungba", "먹보 햄스터"),
    ("ramjwi", "4", "람쥐썬더", "Ramjwi", "번개 망치 다람쥐"),
    ("geobukking", "5", "거북킹", "Geobukking", "로켓 부스터 거북"),
    ("cheezepang", "6", "치즈팡", "Cheezepang", "치즈 고양이"),
    ("capybaratte", "7", "카피바라떼", "Capybaratte", "평온 카피바라"),
    ("penguin", "8", "펭귄총사", "Penguin", "망토 펭귄"),
]
CELL = 560
LABEL_H = 120
COLS, ROWS = 4, 2
PAD = 16

FONT_KR = str(ROOT.parents[0] / "assets" / "fonts" / "Jua-Regular.ttf")
FONT_EN = str(ROOT.parents[0] / "assets" / "fonts" / "BarlowCondensed-Bold.ttf")

W = COLS * (CELL + PAD) + PAD
H = ROWS * (CELL + LABEL_H + PAD) + PAD
sheet = Image.new("RGB", (W, H), (24, 26, 34))
draw = ImageDraw.Draw(sheet)
f_name = ImageFont.truetype(FONT_KR, 54)
f_num = ImageFont.truetype(FONT_EN, 64)
f_sub = ImageFont.truetype(FONT_KR, 28)
f_badge = ImageFont.truetype(FONT_EN, 46)

for i, (cid, num, kr, en, tag) in enumerate(CHARS):
    col, row = i % COLS, i // COLS
    x = PAD + col * (CELL + PAD)
    y = PAD + row * (CELL + LABEL_H + PAD)
    im = Image.open(ROOT / "chars" / f"{cid}.png").convert("RGB").resize((CELL, CELL), Image.LANCZOS)
    sheet.paste(im, (x, y))
    # label strip
    ly = y + CELL
    draw.rectangle([x, ly, x + CELL, ly + LABEL_H], fill=(247, 242, 232))
    # number badge
    draw.ellipse([x + 10, ly + 14, x + 104, ly + 108], fill=(219, 58, 48))
    nb = num
    bb = draw.textbbox((0, 0), nb, font=f_badge)
    draw.text((x + 57 - (bb[2] - bb[0]) / 2 - bb[0], ly + 61 - (bb[3] - bb[1]) / 2 - bb[1]), nb,
              font=f_badge, fill=(255, 255, 255))
    draw.text((x + 118, ly + 10), f"{kr}", font=f_name, fill=(24, 26, 34))
    draw.text((x + 118, ly + 72), f"{en}  /  {tag}", font=f_sub, fill=(96, 96, 106))

out = ROOT / "chars_sheet.jpg"
sheet.save(out, "JPEG", quality=90, optimize=True)
print("saved", out, sheet.size, out.stat().st_size)
