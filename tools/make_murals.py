#!/usr/bin/env python3
"""يرسم لوحات الزينة (جداريات المقطورة) بأسلوب التريلات العراقية/الديكوترا.
الاستخدام: python3 tools/make_murals.py <مجلد الإخراج> <خط عربي ttf>"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops

OUT = sys.argv[1]
FONT = sys.argv[2]
W, H = 1536, 320
os.makedirs(OUT, exist_ok=True)


def grad(c1, c2, vertical=True, w=W, h=H):
    im = Image.new("RGB", (w, h))
    px = im.load()
    n = h if vertical else w
    for i in range(n):
        t = i / (n - 1)
        c = tuple(int(c1[k] + (c2[k] - c1[k]) * t) for k in range(3))
        if vertical:
            for x in range(w):
                px[x, i] = c
        else:
            for y in range(h):
                px[i, y] = c
    return im


def glow_text(im, text, xy, size, fill, glow, anchor="mm", blur=10):
    f = ImageFont.truetype(FONT, size)
    layer = Image.new("RGBA", im.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.text(xy, text, font=f, fill=glow, anchor=anchor, direction="rtl", language="ar")
    layer = layer.filter(ImageFilter.GaussianBlur(blur))
    im.paste(layer, (0, 0), layer)
    d = ImageDraw.Draw(im)
    d.text(xy, text, font=f, fill=(20, 10, 0), anchor=anchor, direction="rtl", language="ar", stroke_width=max(2, size // 18), stroke_fill=(20, 10, 0))
    d.text(xy, text, font=f, fill=fill, anchor=anchor, direction="rtl", language="ar")


def frame(im, col=(230, 180, 60)):
    d = ImageDraw.Draw(im)
    d.rectangle([4, 4, W - 5, H - 5], outline=col, width=8)
    d.rectangle([16, 16, W - 17, H - 17], outline=tuple(int(c * 0.6) for c in col), width=3)


def palm(d, x, base, h, col, rng):
    # جذع منحني + سعف
    lean = rng.uniform(-0.25, 0.25)
    pts = []
    for i in range(12):
        t = i / 11
        pts.append((x + lean * h * t * t, base - h * t))
    for i in range(len(pts) - 1):
        w = int(14 - 8 * i / 11)
        d.line([pts[i], pts[i + 1]], fill=col, width=w)
    tx, ty = pts[-1]
    for k in range(11):
        a = -math.pi * 0.95 + k * math.pi * 0.19 + rng.uniform(-0.1, 0.1)
        L = h * rng.uniform(0.32, 0.45)
        seg = []
        for j in range(9):
            t = j / 8
            seg.append((tx + math.cos(a) * L * t, ty + math.sin(a) * L * t + (L * 0.45) * t * t))
        for j in range(len(seg) - 1):
            d.line([seg[j], seg[j + 1]], fill=col, width=int(9 - j))


def m_sunset():
    rng = random.Random(1)
    im = grad((40, 10, 60), (255, 140, 40))
    d = ImageDraw.Draw(im)
    d.ellipse([W * 0.55 - 110, 150, W * 0.55 + 110, 370], fill=(255, 220, 120))
    sky = im.filter(ImageFilter.GaussianBlur(2))
    im = sky
    d = ImageDraw.Draw(im)
    # نهر يعكس الشمس
    d.rectangle([0, 250, W, H], fill=(60, 25, 50))
    for i in range(40):
        y = 255 + i * 2
        w = 160 - i * 3
        d.line([(W * 0.55 - w, y), (W * 0.55 + w, y)], fill=(255, 190, 90), width=1)
    for x in [80, 210, 330, 980, 1120, 1260, 1420]:
        palm(d, x, 262, rng.uniform(150, 230), (25, 8, 20), rng)
    glow_text(im, "دجلة والفرات", (W * 0.28, 120), 78, (255, 230, 160), (255, 120, 40, 255))
    frame(im)
    return im


def m_ishtar():
    im = Image.new("RGB", (W, H), (18, 55, 130))
    d = ImageDraw.Draw(im)
    bw, bh = 48, 24
    for row in range(H // bh + 1):
        off = (row % 2) * bw // 2
        for col in range(-1, W // bw + 2):
            x = col * bw + off
            y = row * bh
            c = (20 + (row * 7 + col * 13) % 25, 70 + (row * 11 + col * 5) % 30, 160 + (col * 17) % 35)
            d.rectangle([x + 1, y + 1, x + bw - 2, y + bh - 2], fill=c)
    # أقواس ذهبية وأسد مبسط
    for i in range(3):
        cx = W * (0.2 + i * 0.3)
        d.rounded_rectangle([cx - 150, 60, cx + 150, H], radius=150, outline=(235, 190, 70), width=14)
    for cx in [W * 0.2, W * 0.8]:
        y = 205
        d.ellipse([cx - 90, y - 35, cx + 70, y + 35], fill=(240, 195, 80))
        d.ellipse([cx + 40, y - 70, cx + 120, y + 10], fill=(240, 195, 80))
        d.ellipse([cx + 25, y - 85, cx + 135, y + 20], outline=(200, 140, 40), width=10)
        for lx in [-70, -30, 20, 50]:
            d.rectangle([cx + lx, y + 20, cx + lx + 18, y + 80], fill=(240, 195, 80))
        d.line([(cx - 90, y - 10), (cx - 140, y - 60)], fill=(240, 195, 80), width=10)
    for x in range(0, W, 64):
        d.ellipse([x + 20, 18, x + 44, 42], fill=(250, 250, 240))
        d.ellipse([x + 26, 24, x + 38, 36], fill=(235, 190, 70))
    glow_text(im, "بابل", (W * 0.5, 190), 120, (255, 220, 120), (255, 170, 40, 255))
    frame(im)
    return im


def m_flames():
    im = Image.new("RGB", (W, H), (10, 8, 12))
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    rng = random.Random(4)
    for col, scale in [((200, 20, 10, 255), 1.0), ((255, 120, 10, 255), 0.75), ((255, 220, 60, 255), 0.45)]:
        for i in range(26):
            x0 = i * 64 - 40
            h = rng.uniform(140, 280) * scale
            pts = [(x0, H)]
            for j in range(16):
                t = j / 15
                pts.append((x0 + 60 * t + math.sin(t * 6 + i) * 30 * t, H - h * math.sin(t * math.pi) - 20 * t))
            pts.append((x0 + 120, H))
            d.polygon(pts, fill=col)
    layer = layer.filter(ImageFilter.GaussianBlur(3))
    im.paste(layer, (0, 0), layer)
    glow_text(im, "أسطورة الطريق", (W * 0.5, 110), 96, (255, 245, 200), (255, 80, 20, 255), blur=14)
    frame(im, (220, 220, 220))
    return im


def m_callig():
    im = grad((90, 5, 15), (30, 0, 5))
    d = ImageDraw.Draw(im)
    for i in range(0, W, 40):
        d.line([(i, 0), (i - 200, H)], fill=(110, 15, 25), width=2)
    glow_text(im, "ما شاء الله", (W * 0.76, 165), 104, (255, 215, 110), (255, 170, 50, 255), blur=12)
    glow_text(im, "توكلت على الله", (W * 0.25, 165), 92, (255, 215, 110), (255, 170, 50, 255), blur=12)
    d = ImageDraw.Draw(im)
    for cx in [W * 0.5]:
        for r in [26, 46, 66]:
            d.ellipse([cx - r, 160 - r, cx + r, 160 + r], outline=(240, 190, 80), width=4)
    frame(im)
    return im


def m_marsh():
    rng = random.Random(7)
    im = grad((255, 190, 120), (120, 170, 190))
    d = ImageDraw.Draw(im)
    d.ellipse([W * 0.7 - 70, 70, W * 0.7 + 70, 210], fill=(255, 235, 170))
    d.rectangle([0, 220, W, H], fill=(70, 120, 140))
    for i in range(30):
        y = 225 + i * 3
        d.line([(0, y), (W, y)], fill=(90 + i, 140 + i, 160), width=1)
    # قصب
    for k in range(260):
        x = rng.uniform(0, W)
        if 0.35 * W < x < 0.62 * W:
            continue
        h = rng.uniform(60, 190)
        d.line([(x, 232), (x + rng.uniform(-10, 10), 232 - h)], fill=(40, 60, 30), width=3)
        d.ellipse([x - 4, 232 - h - 14, x + 4, 232 - h + 4], fill=(110, 80, 40))
    # مشحوف
    bx = W * 0.47
    d.polygon([(bx - 230, 232), (bx + 230, 232), (bx + 300, 205), (bx + 170, 248), (bx - 170, 248), (bx - 300, 205)], fill=(30, 20, 15))
    d.line([(bx + 60, 236), (bx + 140, 110)], fill=(30, 20, 15), width=6)
    d.ellipse([bx + 50, 150, bx + 90, 190], fill=(30, 20, 15))
    d.rectangle([bx + 55, 185, bx + 85, 235], fill=(30, 20, 15))
    glow_text(im, "الأهوار", (W * 0.2, 110), 96, (255, 250, 230), (40, 90, 60, 255))
    frame(im)
    return im


def m_mountains():
    rng = random.Random(9)
    im = grad((120, 180, 235), (230, 240, 250))
    d = ImageDraw.Draw(im)
    for layer, (col, base, amp) in enumerate([((150, 160, 185), 170, 110), ((95, 120, 100), 220, 90), ((50, 90, 55), 270, 60)]):
        pts = [(0, H)]
        x = 0
        while x <= W:
            pts.append((x, base - amp * (0.5 + 0.5 * math.sin(x * 0.006 + layer * 2) * math.cos(x * 0.0021 + layer)) - rng.uniform(0, 12)))
            x += 24
        pts.append((W, H))
        d.polygon(pts, fill=col)
        if layer == 0:
            for (px, py) in pts[1:-1]:
                if py < base - amp * 0.75:
                    d.polygon([(px - 30, py + 22), (px, py), (px + 30, py + 22)], fill=(250, 250, 255))
    glow_text(im, "جبال كردستان", (W * 0.5, 80), 80, (255, 255, 255), (40, 70, 120, 255))
    frame(im, (240, 240, 245))
    return im


def m_flag():
    im = Image.new("RGB", (W, H), (0, 0, 0))
    d = ImageDraw.Draw(im)
    for x in range(W):
        o = math.sin(x * 0.012) * 18
        d.line([(x, 0), (x, 107 + o)], fill=(205, 20, 30))
        d.line([(x, 107 + o), (x, 213 + o)], fill=(245, 245, 245))
        d.line([(x, 213 + o), (x, H)], fill=(15, 15, 15))
    glow_text(im, "العراق", (W * 0.5, 162), 120, (20, 120, 60), (255, 255, 255, 200), blur=8)
    frame(im, (240, 200, 80))
    return im


def m_night():
    rng = random.Random(11)
    im = grad((5, 8, 30), (40, 30, 70))
    d = ImageDraw.Draw(im)
    for i in range(260):
        x, y = rng.uniform(0, W), rng.uniform(0, 230)
        r = rng.choice([1, 1, 1, 2, 2, 3])
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 230))
    cx, cy = W * 0.18, 110
    d.ellipse([cx - 70, cy - 70, cx + 70, cy + 70], fill=(255, 240, 190))
    d.ellipse([cx - 40, cy - 85, cx + 95, cy + 55], fill=(18, 18, 48))
    pts = [(0, H)]
    for x in range(0, W + 24, 24):
        pts.append((x, 255 - 30 * math.sin(x * 0.004) - 18 * math.sin(x * 0.011)))
    pts.append((W, H))
    d.polygon(pts, fill=(110, 70, 40))
    # جمال
    for bx in [W * 0.62, W * 0.7, W * 0.78]:
        by = 235 - 30 * math.sin(bx * 0.004)
        d.ellipse([bx - 40, by - 50, bx + 30, by - 15], fill=(30, 18, 12))
        d.ellipse([bx - 20, by - 68, bx + 10, by - 40], fill=(30, 18, 12))
        d.line([(bx + 25, by - 35), (bx + 50, by - 75)], fill=(30, 18, 12), width=10)
        d.ellipse([bx + 40, by - 88, bx + 66, by - 70], fill=(30, 18, 12))
        for lx in [-30, -18, 12, 22]:
            d.line([(bx + lx, by - 20), (bx + lx, by + 18)], fill=(30, 18, 12), width=6)
    glow_text(im, "ليل الصحراء", (W * 0.42, 120), 86, (255, 240, 200), (120, 80, 255, 255))
    frame(im, (200, 180, 255))
    return im


def m_arabesque():
    im = Image.new("RGB", (W, H), (8, 70, 75))
    d = ImageDraw.Draw(im)
    s = 80
    for gy in range(-1, H // s + 2):
        for gx in range(-1, W // s + 2):
            cx = gx * s + (s // 2 if gy % 2 else 0)
            cy = gy * s
            pts = []
            for k in range(16):
                a = k * math.pi / 8
                r = 34 if k % 2 == 0 else 15
                pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
            d.polygon(pts, outline=(235, 190, 80), fill=(10, 90, 95))
            d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=(240, 200, 90))
    d.rounded_rectangle([W * 0.3, 90, W * 0.7, 230], radius=40, fill=(8, 50, 55), outline=(240, 200, 90), width=6)
    glow_text(im, "الله يحفظك", (W * 0.5, 160), 92, (255, 225, 140), (240, 180, 60, 255))
    frame(im)
    return im


def m_speed():
    im = grad((10, 20, 60), (0, 140, 220), vertical=False)
    d = ImageDraw.Draw(im)
    rng = random.Random(13)
    for i in range(70):
        y = rng.uniform(10, H - 10)
        x = rng.uniform(0, W)
        L = rng.uniform(100, 500)
        d.line([(x, y), (x + L, y)], fill=(180, 230, 255), width=rng.choice([2, 3, 5]))
    for bx in [W * 0.12, W * 0.88]:
        pts = [(bx, 20), (bx - 50, 170), (bx - 5, 165), (bx - 40, 300), (bx + 50, 130), (bx + 5, 135), (bx + 40, 20)]
        d.polygon(pts, fill=(255, 230, 40), outline=(255, 255, 255))
    glow_text(im, "ملك الطرق السريعة", (W * 0.5, 165), 104, (255, 255, 255), (0, 200, 255, 255), blur=14)
    frame(im, (255, 230, 40))
    return im


def m_malwiya():
    # هدية: ملوية سامراء بالغروب
    im = grad((60, 20, 50), (250, 160, 70))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 262, W, H], fill=(120, 70, 40))
    cx, base = W * 0.72, 262
    for i in range(7):
        w0 = 150 - i * 19
        y0 = base - i * 30
        d.polygon([(cx - w0, y0), (cx + w0, y0), (cx + w0 - 10, y0 - 30), (cx - w0 + 10, y0 - 30)], fill=(150 - i * 6, 95 - i * 4, 55))
        d.line([(cx - w0 + 4, y0 - 4), (cx + w0 - 14, y0 - 26)], fill=(90, 55, 30), width=5)
    d.rectangle([cx - 14, base - 240, cx + 14, base - 210], fill=(130, 80, 45))
    glow_text(im, "ملوية سامراء", (W * 0.3, 150), 96, (255, 235, 180), (255, 130, 50, 255))
    frame(im, (255, 210, 120))
    return im


def m_goldpalm():
    # هدية: نخلة ذهبية على أسود
    rng = random.Random(21)
    im = Image.new("RGB", (W, H), (8, 6, 4))
    d = ImageDraw.Draw(im)
    for x in [150, 420, 1110, 1380]:
        palm(d, x, 300, rng.uniform(200, 250), (235, 180, 60), rng)
    for i in range(160):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        d.ellipse([x, y, x + 2, y + 2], fill=(255, 220, 120))
    glow_text(im, "عراق الذهب", (W * 0.5, 165), 110, (255, 220, 110), (255, 170, 30, 255), blur=12)
    frame(im, (235, 180, 60))
    return im


def m_father():
    # هدية آخر فصل: تريلة الأب
    im = grad((5, 10, 30), (30, 40, 90))
    d = ImageDraw.Draw(im)
    rng = random.Random(33)
    for i in range(120):
        x, y = rng.uniform(0, W), rng.uniform(0, 200)
        d.ellipse([x, y, x + 2, y + 2], fill=(230, 230, 255))
    d.ellipse([W * 0.85 - 40, 30, W * 0.85 + 40, 110], fill=(250, 245, 220))
    d.rectangle([0, 270, W, H], fill=(25, 25, 30))
    for x in range(0, W, 90):
        d.rectangle([x, 292, x + 50, 298], fill=(240, 210, 80))
    # تريلة حمرة سلويت
    x0 = 860
    d.rectangle([x0, 160, x0 + 120, 262], fill=(170, 20, 15))
    d.rectangle([x0 + 125, 120, x0 + 560, 255], fill=(200, 200, 205))
    for wx in [x0 + 30, x0 + 95, x0 + 420, x0 + 480, x0 + 530]:
        d.ellipse([wx - 22, 245, wx + 22, 289], fill=(15, 15, 15))
    for k in range(12):
        d.ellipse([x0 + 140 + k * 34, 126, x0 + 152 + k * 34, 138], fill=(255, 200, 60))
    glow_text(im, "على خطى أبوي", (W * 0.3, 150), 100, (255, 230, 170), (255, 80, 40, 255), blur=12)
    frame(im, (255, 200, 80))
    return im


ART = {
    "malwiya": m_malwiya, "goldpalm": m_goldpalm, "father": m_father,
    "sunset": m_sunset, "ishtar": m_ishtar, "flames": m_flames, "callig": m_callig, "marsh": m_marsh,
    "mountains": m_mountains, "flag": m_flag, "night": m_night, "arabesque": m_arabesque, "speed": m_speed,
}
for k, fn in ART.items():
    im = fn()
    im.save(os.path.join(OUT, "mural_%s.jpg" % k), quality=88)
    print("mural", k)
