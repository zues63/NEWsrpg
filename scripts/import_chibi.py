"""将 4 方向 Q 版原图转换为严格 32x48 硬边像素风精灵表（128x48），并绘制 24x40 精准硬边像素武器/盾牌。

规范：
- 角色精灵表：128x48 RGBA（4 列，单帧 32x48），列顺序固定为 [北/背, 东/右, 南/正, 西/左]，脚底齐 y=46，Alpha 仅 0/255。
- 武器/盾牌：24x40 RGBA，竖直朝上居中，握柄支点位于底部向上 6px（y=34），Alpha 仅 0/255。
- 同时生成 8x 放大审阅图：tests/pixel_review_chibi.png 与 tests/pixel_review_weapons.png。
"""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageOps
from import_portraits import remove_white_bg

ROOT = Path(__file__).resolve().parents[1]
CHIBI_RAW = ROOT / "assets" / "chibi_raw"
CHIBI_ISO_RAW = ROOT / "assets" / "chibi_iso_raw"
CHIBI_OUT = ROOT / "assets" / "chibi"
WEAPON_OUT = ROOT / "assets" / "weapons"
REVIEW_DIR = ROOT / "tests"

CHAR_ORDER = [
    "shen", "lu", "tang", "wen", "chi", "ruan", "su", "ye",
    "pei", "qi", "captain", "harbor_captain", "thomas",
    "visa_officer", "civilian_0", "civilian_1", "civilian_2", "swordsman",
    "knight", "archer", "mage", "cleric", "oath",
]
# 2 视图配置：swap=True 表示左列是背面、右列是正面；flip_front/flip_back 表示该视图原图朝右需先翻转为朝左
ISO_2DIR_SPEC: dict[str, dict[str, bool]] = {}


def ensure_transparent(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    corners = [
        rgba.getpixel((0, 0))[3],
        rgba.getpixel((w - 1, 0))[3],
        rgba.getpixel((0, h - 1))[3],
        rgba.getpixel((w - 1, h - 1))[3],
    ]
    if sum(1 for a in corners if a < 20) >= 3:
        return rgba
    return remove_white_bg(rgba, threshold=240, feather=12)


def split_columns_by_alpha(rgba: Image.Image, expected_cols: int = 4) -> list[Image.Image]:
    w, h = rgba.size
    alpha = rgba.getchannel("A")
    px = alpha.load()
    col_has_ink = [any(px[x, y] > 24 for y in range(h)) for x in range(w)]
    spans: list[tuple[int, int]] = []
    start = None
    for x, has in enumerate(col_has_ink):
        if has and start is None:
            start = x
        elif not has and start is not None:
            if x - start >= 16:
                spans.append((start, x))
            start = None
    if start is not None and w - start >= 16:
        spans.append((start, w))
    if len(spans) == expected_cols:
        return [rgba.crop((s, 0, e, h)) for s, e in spans]
    step = w / float(expected_cols)
    return [rgba.crop((int(round(i * step)), 0, int(round((i + 1) * step)), h)) for i in range(expected_cols)]


def pixelize_chibi_frame(col_img: Image.Image, direction: int, max_colors: int = 26) -> Image.Image:
    """将高清 Q 版单帧转为精致 32x48 硬边像素小人。

    direction: 0=北(背), 1=东(右), 2=南(正), 3=西(左)
    """
    bbox = col_img.getbbox()
    if bbox:
        col_img = col_img.crop(bbox)

    # 预先将边缘半透明灰底去干净，并略微拉升局部饱和度与对比度，防止缩小变灰暗
    src = col_img.convert("RGBA")
    spx = src.load()
    sw, sh = src.size
    for y in range(sh):
        for x in range(sw):
            r, g, b, a = spx[x, y]
            if a < 128:
                spx[x, y] = (0, 0, 0, 0)
            else:
                spx[x, y] = (r, g, b, 255)

    rgb = Image.new("RGB", (sw, sh), (34, 30, 32))
    rgb.paste(src, (0, 0), src)
    rgb = ImageEnhance.Brightness(rgb).enhance(1.06)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.16)
    rgb = ImageEnhance.Color(rgb).enhance(1.30)
    rgb = ImageEnhance.Sharpness(rgb).enhance(1.30)

    # 目标大小：严格保住 40px 高度（1:1 比例一致），超宽蓬松头发最多压到 31px 宽
    target_h = 40
    scale = target_h / float(max(1, sh))
    nw = max(14, int(round(sw * scale)))
    nh = target_h
    if nw > 31:
        scale = 31.0 / float(sw)
        nw = 31
        nh = max(34, int(round(sh * scale)))

    rgb_small = rgb.resize((nw, nh), Image.Resampling.BOX)
    alpha_small = src.getchannel("A").resize((nw, nh), Image.Resampling.BILINEAR)

    ox = (32 - nw) // 2
    oy = 46 - nh
    frame = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
    fpx = frame.load()
    rpx = rgb_small.load()
    apx = alpha_small.load()

    mask = [[False] * 32 for _ in range(48)]
    for y in range(nh):
        for x in range(nw):
            if apx[x, y] >= 122:
                fx, fy = ox + x, oy + y
                if 0 <= fx < 32 and 0 <= fy < 48:
                    mask[fy][fx] = True
                    fpx[fx, fy] = (*rpx[x, y], 255)

    for y in range(48):
        for x in range(32):
            if not mask[y][x]:
                continue
            neighbors = sum(
                1
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
                if 0 <= x + dx < 32 and 0 <= y + dy < 48 and mask[y + dy][x + dx]
            )
            if neighbors == 0:
                mask[y][x] = False
                fpx[x, y] = (0, 0, 0, 0)

    # 显著性+色相分桶加权量化：保护深蓝外套、橄榄绿斗篷、紫衣等冷色不被棕色头发吞并
    fg_pixels = [(x, y, fpx[x, y][:3]) for y in range(48) for x in range(32) if mask[y][x]]
    if fg_pixels:
        weighted_cols: list[tuple[int, int, int]] = []
        for _, _, col in fg_pixels:
            r, g, b = col
            sat = max(r, g, b) - min(r, g, b)
            is_cool = (b >= r + 6 and b >= g) or (g >= r + 4 and g >= b - 4)
            repeat = 8 if is_cool else (4 if sat > 45 else (2 if sat > 24 else 1))
            weighted_cols.extend([col] * repeat)
        strip = Image.new("RGB", (len(weighted_cols), 1))
        for i, col in enumerate(weighted_cols):
            strip.putpixel((i, 0), col)
        pal_img = strip.quantize(colors=max_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
        # 提取调色板，手动将每个前景像素映射到最近调色板颜色
        palette_raw = pal_img.getpalette() or []
        palette = [
            (palette_raw[i * 3], palette_raw[i * 3 + 1], palette_raw[i * 3 + 2])
            for i in range(min(max_colors, len(palette_raw) // 3))
        ]
        if palette:
            for x, y, col in fg_pixels:
                cr, cg, cb = col
                best = min(palette, key=lambda p: (p[0] - cr) ** 2 + (p[1] - cg) ** 2 + (p[2] - cb) ** 2)
                fpx[x, y] = (*best, 255)

    # 精修 1px 染色暗外轮廓
    outline_updates: list[tuple[int, int, tuple[int, int, int, int]]] = []
    for y in range(48):
        for x in range(32):
            if not mask[y][x]:
                continue
            is_edge = any(
                not (0 <= x + dx < 32 and 0 <= y + dy < 48 and mask[y + dy][x + dx])
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1))
            )
            if is_edge:
                r, g, b, _ = fpx[x, y]
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                if lum > 78:
                    factor = 0.38 if lum > 135 else 0.54
                    nr = max(28, int(r * factor + 8))
                    ng = max(22, int(g * factor + 6))
                    nb = max(22, int(b * factor + 6))
                    outline_updates.append((x, y, (nr, ng, nb, 255)))
    for x, y, col in outline_updates:
        fpx[x, y] = col

    # 眼部与五官锐化（从原像素块提取真眼瞳黑点，避免眼睛发虚）
    if direction in (1, 2, 3):
        eye_y_min = oy + int(nh * 0.35)
        eye_y_max = oy + int(nh * 0.54)
        for y in range(max(0, eye_y_min), min(48, eye_y_max)):
            for x in range(1, 31):
                if not mask[y][x]:
                    continue
                sy = y - oy
                sx = x - ox
                if 0 <= sx < nw and 0 <= sy < nh:
                    sr, sg, sb = rpx[sx, sy]
                    slum = 0.299 * sr + 0.587 * sg + 0.114 * sb
                    inner = (
                        mask[y][x - 1]
                        and mask[y][x + 1]
                        and (y - 1 >= 0 and mask[y - 1][x])
                        and (y + 1 < 48 and mask[y + 1][x])
                    )
                    if inner and slum < 92:
                        fpx[x, y] = (max(24, int(sr * 0.65)), max(18, int(sg * 0.65)), max(18, int(sb * 0.65)), 255)

    return frame


# ----------------- 24x40 硬边像素武器像素画绘制器 -----------------

def new_weapon_canvas() -> Image.Image:
    return Image.new("RGBA", (24, 40), (0, 0, 0, 0))


def set_px(img: Image.Image, x: int, y: int, col: tuple[int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), (*col, 255))


def vline(img: Image.Image, x: int, y0: int, y1: int, col: tuple[int, int, int]) -> None:
    for y in range(min(y0, y1), max(y0, y1) + 1):
        set_px(img, x, y, col)


def hline(img: Image.Image, x0: int, x1: int, y: int, col: tuple[int, int, int]) -> None:
    for x in range(min(x0, x1), max(x0, x1) + 1):
        set_px(img, x, y, col)


def add_pixel_outline(img: Image.Image, outline_col: tuple[int, int, int] = (34, 24, 20)) -> Image.Image:
    """在透明像素外围自动勾勒 1px 深色硬边轮廓（保留已自绘外轮廓）。"""
    out = img.copy()
    src_px = img.load()
    dst_px = out.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            if src_px[x, y][3] > 0:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src_px[nx, ny][3] > 0:
                    dst_px[x, y] = (*outline_col, 255)
                    break
    return out


def draw_sword(tier: int) -> Image.Image:
    """绘制 24x40 像素长剑（参照用户参考图右侧独立长剑，握柄支点在 y=34）。"""
    img = new_weapon_canvas()
    if tier == 1:
        blade_l, blade_r, edge = (182, 188, 198), (112, 118, 128), (146, 152, 162)
        guard, grip, pommel = (132, 92, 54), (96, 62, 38), (140, 146, 156)
    elif tier == 2:
        blade_l, blade_r, edge = (224, 234, 246), (138, 154, 174), (186, 200, 218)
        guard, grip, pommel = (160, 174, 192), (72, 82, 102), (188, 200, 216)
    else:
        blade_l, blade_r, edge = (252, 246, 224), (168, 156, 134), (218, 206, 180)
        guard, grip, pommel = (212, 162, 68), (110, 56, 42), (222, 174, 72)

    # 剑尖 (y=4..7)
    set_px(img, 12, 4, blade_l)
    set_px(img, 11, 5, blade_l)
    set_px(img, 12, 5, blade_l)
    set_px(img, 11, 6, blade_l)
    set_px(img, 12, 6, blade_r)
    # 剑身 (y=7..28)：左亮右暗双面剑脊，Tier3 加宽1px并在中心闪金光
    top_y = 6 if tier >= 2 else 7
    for y in range(top_y, 29):
        set_px(img, 11, y, blade_l)
        set_px(img, 12, y, blade_r if y % 4 != 0 or tier == 1 else edge)
        if tier >= 2 and y >= 9:
            set_px(img, 10, y, edge if tier == 2 else blade_l)
            set_px(img, 13, y, blade_r)
    # 十字护手 (y=29..31)
    half_g = 4 if tier == 1 else (5 if tier == 2 else 6)
    hline(img, 12 - half_g, 11 + half_g, 30, guard)
    hline(img, 12 - half_g + 1, 10 + half_g, 29, guard)
    if tier == 3:
        # 护手尖端翘起 + 中心火焰宝石
        set_px(img, 12 - half_g, 29, (242, 196, 86))
        set_px(img, 11 + half_g, 29, (242, 196, 86))
        set_px(img, 11, 30, (255, 168, 52))
        set_px(img, 12, 30, (255, 224, 96))
    # 握柄 (y=31..35，中心支点 y=34)
    for y in range(31, 36):
        set_px(img, 11, y, grip)
        set_px(img, 12, y, (grip[0] + 18, grip[1] + 14, grip[2] + 10) if y % 2 == 0 else grip)
    # 配重球 (y=36..37)
    hline(img, 11, 12, 36, pommel)
    hline(img, 11, 12, 37, (pommel[0] - 25, pommel[1] - 25, pommel[2] - 25))
    if tier == 3:
        set_px(img, 11, 36, (255, 194, 72))
    return add_pixel_outline(img, (32, 24, 22))


def draw_spear(tier: int) -> Image.Image:
    img = new_weapon_canvas()
    shaft = (122, 82, 48) if tier == 1 else ((92, 68, 52) if tier == 2 else (136, 94, 48))
    shaft_hi = (154, 108, 66) if tier < 3 else (196, 154, 68)
    # 枪杆 (y=15..38，支点 y=34 在下段握持处)
    for y in range(15, 39):
        set_px(img, 11, y, shaft_hi if y % 3 == 0 else shaft)
        set_px(img, 12, y, shaft)
    # 枪头 (y=2..14)，尖端逐级收敛
    metal_l = (196, 206, 218) if tier == 1 else ((220, 232, 246) if tier == 2 else (246, 244, 226))
    metal_r = (122, 134, 150) if tier == 1 else ((138, 156, 178) if tier == 2 else (178, 154, 110))
    set_px(img, 11, 2, metal_l)
    set_px(img, 11, 3, metal_l)
    set_px(img, 12, 3, metal_r)
    for y in range(4, 14):
        set_px(img, 11, y, metal_l)
        set_px(img, 12, y, metal_r)
        if y >= 7 and y <= 12:
            if tier >= 2 or y >= 9:
                set_px(img, 10, y, metal_l)
                set_px(img, 13, y, metal_r)
    # 枪颈护环 (y=14..15)
    collar = (186, 144, 62) if tier >= 2 else (138, 142, 152)
    hline(img, 9 if tier == 3 else 10, 14 if tier == 3 else 13, 14, collar)
    if tier == 3:
        set_px(img, 8, 13, (238, 194, 84))
        set_px(img, 15, 13, (238, 194, 84))
        set_px(img, 11, 14, (110, 220, 246))
        set_px(img, 12, 14, (110, 220, 246))
    return add_pixel_outline(img, (32, 24, 22))


def draw_bow(tier: int) -> Image.Image:
    img = new_weapon_canvas()
    wood = (146, 94, 52) if tier == 1 else ((114, 86, 68) if tier == 2 else (206, 162, 68))
    wood_hi = (182, 126, 74) if tier == 1 else ((176, 188, 206) if tier == 2 else (246, 212, 112))
    string_col = (212, 206, 192) if tier < 3 else (158, 232, 250)
    # 连续平滑像素弓弧（每行 x 最多变化 1px，避免包边后出现锯齿断口）
    curve = [
        (8, 5), (9, 5), (9, 6), (10, 6), (10, 7), (11, 7), (11, 8), (11, 9),
        (12, 9), (12, 10), (12, 11), (13, 12), (13, 13), (13, 14), (14, 15), (14, 16),
        (14, 17), (14, 18), (14, 19), (14, 20), (14, 21), (14, 22), (14, 23), (14, 24),
        (14, 25), (13, 26), (13, 27), (13, 28), (12, 29), (12, 30), (12, 31),
        (11, 31), (11, 32), (11, 33), (10, 33), (10, 34), (9, 34), (9, 35), (8, 35),
    ]
    for x, y in curve:
        set_px(img, x, y, wood_hi if y in range(16, 25) or y < 8 or y > 32 else wood)
        set_px(img, x + 1, y, wood)
    # 弓弦 (x=8, y=6..34)
    vline(img, 8, 6, 34, string_col)
    if tier == 3:
        set_px(img, 14, 20, (124, 232, 252))
        set_px(img, 15, 20, (246, 224, 136))
    return add_pixel_outline(img, (32, 24, 22))


def draw_staff(tier: int) -> Image.Image:
    img = new_weapon_canvas()
    wood = (128, 86, 52) if tier == 1 else ((104, 72, 50) if tier == 2 else (142, 92, 48))
    gold = (196, 154, 68) if tier >= 2 else (152, 112, 68)
    gem = (120, 214, 156) if tier == 1 else ((104, 208, 248) if tier == 2 else (255, 196, 78))
    gem_hi = (224, 255, 240) if tier == 1 else ((220, 248, 255) if tier == 2 else (255, 248, 208))

    # 杖杆 (y=13..37)
    for y in range(13, 38):
        set_px(img, 11, y, wood)
        set_px(img, 12, y, (wood[0] + 18, wood[1] + 14, wood[2] + 10) if y % 4 == 0 else wood)
    # 杖头托座与宝石 (y=4..12)
    hline(img, 10, 13, 12, gold)
    hline(img, 9, 14, 11, gold)
    for y in range(6, 11):
        for x in range(10, 14):
            set_px(img, x, y, gem)
    set_px(img, 11, 7, gem_hi)
    set_px(img, 11, 8, gem_hi)
    if tier >= 2:
        # 两侧护翼
        for y in range(5, 11):
            set_px(img, 8, y, gold)
            set_px(img, 15, y, gold)
        set_px(img, 9, 4, gold)
        set_px(img, 14, 4, gold)
    if tier == 3:
        # 顶冠光环
        hline(img, 11, 12, 3, (255, 224, 112))
        set_px(img, 11, 4, (255, 244, 186))
    return add_pixel_outline(img, (30, 24, 26))


def draw_dagger(tier: int) -> Image.Image:
    img = new_weapon_canvas()
    blade_l = (196, 204, 214) if tier == 1 else ((226, 236, 248) if tier == 2 else (142, 212, 236))
    blade_r = (118, 126, 138) if tier == 1 else ((146, 162, 184) if tier == 2 else (86, 138, 174))
    guard = (132, 92, 54) if tier == 1 else ((172, 182, 198) if tier == 2 else (216, 168, 72))
    grip = (92, 58, 38)
    # 短刃 (y=16..28)
    set_px(img, 12, 16, blade_l)
    set_px(img, 11, 17, blade_l)
    set_px(img, 12, 17, blade_r)
    for y in range(18, 29):
        set_px(img, 11, y, blade_l)
        set_px(img, 12, y, blade_r)
        if tier >= 2 and y >= 21:
            set_px(img, 13, y, blade_r)
    hline(img, 9, 14, 29, guard)
    hline(img, 10, 13, 30, guard)
    for y in range(31, 36):
        set_px(img, 11, y, grip)
        set_px(img, 12, y, grip)
    hline(img, 11, 12, 36, guard)
    return add_pixel_outline(img, (28, 24, 28))


def draw_shield(tier: int) -> Image.Image:
    img = new_weapon_canvas()
    rim = (136, 142, 152) if tier == 1 else ((192, 202, 216) if tier == 2 else (222, 176, 72))
    face = (132, 88, 52) if tier == 1 else ((56, 84, 136) if tier == 2 else (44, 68, 118))
    emblem = (176, 182, 192) if tier == 1 else ((226, 194, 96) if tier == 2 else (252, 224, 112))
    # 盾体 (y=12..34, x=5..18)
    for y in range(12, 34):
        half_w = 6 if y < 27 else max(2, 6 - (y - 26))
        for x in range(12 - half_w, 12 + half_w):
            is_border = (y in (12, 33)) or (x in (12 - half_w, 11 + half_w))
            set_px(img, x, y, rim if is_border else face)
    # 中央十字徽章
    vline(img, 11, 17, 27, emblem)
    vline(img, 12, 17, 27, emblem)
    hline(img, 8, 15, 21, emblem)
    hline(img, 8, 15, 22, emblem)
    return add_pixel_outline(img, (28, 22, 22))


def build_weapons() -> list[str]:
    WEAPON_OUT.mkdir(parents=True, exist_ok=True)
    specs = {
        "sword": (draw_sword, ["iron_sword", "steel_sword", "crown_sword"]),
        "spear": (draw_spear, ["long_spear", "steel_spear", "crown_spear"]),
        "bow": (draw_bow, ["hunter_bow", "war_bow", "star_bow"]),
        "staff": (draw_staff, ["wood_staff", "sage_staff", "crown_staff"]),
        "dagger": (draw_dagger, ["short_dagger", "steel_dagger", "crown_dagger"]),
        "shield": (draw_shield, ["wood_shield", "iron_shield", "crown_shield"]),
    }
    saved = []
    for kind, (fn, item_ids) in specs.items():
        for idx, item_id in enumerate(item_ids, start=1):
            wimg = fn(idx)
            wimg.save(WEAPON_OUT / f"{item_id}.png", optimize=True)
            if idx == 1:
                wimg.save(WEAPON_OUT / f"{kind}.png", optimize=True)
            saved.append(item_id)
    return saved


def build_review_sheets(chibi_ids: list[str], weapon_ids: list[str], out_name: str = "pixel_review_chibi.png", include_extra: bool = True) -> None:
    """生成 6x 放大 + 1x 原尺寸审阅拼图，模仿用户参考图排布，便于逐格视觉审查。"""
    bg = (31, 41, 51, 255)
    card_bg = (39, 51, 63, 255)
    border = (78, 96, 114, 255)
    scale = 6
    cw, ch = 32 * scale, 48 * scale  # 192 x 288
    pad = 12
    # 每行 1 个角色：4 个 3/4 等距方向 [右前3/4(1), 左前3/4(2), 右后3/4(0), 左后3/4(3)] + 1 个原尺寸条
    cols_order = [1, 2, 0, 3]
    row_w = pad + (cw + pad) * 4 + 160
    row_h = ch + pad * 2
    sheet = Image.new("RGBA", (row_w, row_h * max(1, len(chibi_ids))), bg)
    draw = ImageDraw.Draw(sheet)

    for r_idx, cid in enumerate(chibi_ids):
        y0 = r_idx * row_h + pad
        sp = Image.open(CHIBI_OUT / f"{cid}.png")
        for c_idx, src_col in enumerate(cols_order):
            x0 = pad + c_idx * (cw + pad)
            draw.rectangle([x0, y0, x0 + cw, y0 + ch], fill=card_bg, outline=border)
            # 1:1 比例标尺线：y=6 头顶, y=26 头身中线 (20px:20px), y=46 脚底
            draw.line([x0, y0 + 6 * scale, x0 + cw, y0 + 6 * scale], fill=(75, 110, 125, 180), width=1)
            draw.line([x0, y0 + 26 * scale, x0 + cw, y0 + 26 * scale], fill=(130, 120, 75, 180), width=1)
            draw.line([x0, y0 + 46 * scale, x0 + cw, y0 + 46 * scale], fill=(66, 95, 110, 180), width=1)
            cell = sp.crop((src_col * 32, 0, (src_col + 1) * 32, 48))
            big = cell.resize((cw, ch), Image.Resampling.NEAREST)
            sheet.alpha_composite(big, (x0, y0))
            sheet.alpha_composite(cell, (x0 + cw - 36, y0 + ch - 52))
        rx = pad + 4 * (cw + pad) + 12
        draw.text((rx, y0 + 12), f"{cid} (128x48)", fill=(235, 220, 185, 255))
        sheet.alpha_composite(sp, (rx, y0 + 44))
    sheet.save(REVIEW_DIR / out_name)
    if not include_extra:
        return

    if "shen" in chibi_ids:
        shen_sp = Image.open(CHIBI_OUT / "shen.png")
        s_sheet = Image.new("RGBA", (pad + (cw + pad) * 5, ch + pad * 2 + 24), bg)
        s_draw = ImageDraw.Draw(s_sheet)
        labels = [(1, "Front-Right 3/4"), (2, "Front-Left 3/4"), (0, "Back-Right 3/4"), (3, "Back-Left 3/4")]
        for idx, (col_idx, lbl) in enumerate(labels):
            x0 = pad + idx * (cw + pad)
            y0 = pad
            s_draw.rectangle([x0, y0, x0 + cw, y0 + ch], fill=card_bg, outline=border)
            for ly, lcol in ((6, (75, 110, 125, 180)), (26, (130, 120, 75, 180)), (46, (66, 95, 110, 180))):
                s_draw.line([x0, y0 + ly * scale, x0 + cw, y0 + ly * scale], fill=lcol, width=1)
            cell = shen_sp.crop((col_idx * 32, 0, (col_idx + 1) * 32, 48))
            s_sheet.alpha_composite(cell.resize((cw, ch), Image.Resampling.NEAREST), (x0, y0))
            s_sheet.alpha_composite(cell, (x0 + cw - 36, y0 + ch - 52))
            s_draw.text((x0 + 8, y0 + ch + 4), lbl, fill=(225, 220, 200, 255))
        wx0 = pad + 4 * (cw + pad)
        s_draw.rectangle([wx0, pad, wx0 + cw, pad + ch], fill=card_bg, outline=border)
        sw = Image.open(WEAPON_OUT / "iron_sword.png")
        s_sheet.alpha_composite(sw.resize((24 * scale, 40 * scale), Image.Resampling.NEAREST), (wx0 + (cw - 24 * scale) // 2, pad + 4 * scale))
        s_sheet.alpha_composite(sw, (wx0 + cw - 28, pad + ch - 44))
        s_draw.text((wx0 + 8, pad + ch + 4), "Iron Sword", fill=(225, 220, 200, 255))
        s_sheet.save(REVIEW_DIR / "pixel_review_shen_iso.png")

    # 武器审阅图（每行 6 件）
    w_scale = 6
    ww, wh = 24 * w_scale, 40 * w_scale  # 144 x 240
    cols = 6
    rows = (len(weapon_ids) + cols - 1) // cols
    wsheet = Image.new("RGBA", (pad + (ww + pad) * cols, pad + (wh + pad) * rows), bg)
    wdraw = ImageDraw.Draw(wsheet)
    for idx, wid in enumerate(weapon_ids):
        r, c = divmod(idx, cols)
        x0 = pad + c * (ww + pad)
        y0 = pad + r * (wh + pad)
        wdraw.rectangle([x0, y0, x0 + ww, y0 + wh], fill=card_bg, outline=border)
        # 握柄支点线 y=34
        py = y0 + 34 * w_scale
        wdraw.line([x0, py, x0 + ww, py], fill=(80, 210, 190, 180), width=1)
        wimg = Image.open(WEAPON_OUT / f"{wid}.png")
        wsheet.alpha_composite(wimg.resize((ww, wh), Image.Resampling.NEAREST), (x0, y0))
        wsheet.alpha_composite(wimg, (x0 + ww - 28, y0 + wh - 44))
        wdraw.text((x0 + 6, y0 + 6), wid, fill=(235, 220, 185, 255))
    wsheet.save(REVIEW_DIR / "pixel_review_weapons.png")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--review-ids", nargs="*", default=[])
    args = parser.parse_args()
    CHIBI_OUT.mkdir(parents=True, exist_ok=True)
    chibi_imported = []
    for char_id in CHAR_ORDER:
        iso2_path = CHIBI_ISO_RAW / f"{char_id}_iso_2dir.png"
        src_path = CHIBI_RAW / f"{char_id}_chibi_4dir.png"
        sheet = Image.new("RGBA", (128, 48), (0, 0, 0, 0))
        if iso2_path.exists():
            clean = ensure_transparent(Image.open(iso2_path))
            cols2 = split_columns_by_alpha(clean, 2)
            spec = ISO_2DIR_SPEC.get(char_id, {})
            if spec.get("swap", False):
                cols2 = [cols2[1], cols2[0]]
            raw_fl = ImageOps.mirror(cols2[0]) if spec.get("flip_front", False) else cols2[0]
            raw_bl = ImageOps.mirror(cols2[1]) if spec.get("flip_back", False) else cols2[1]
            # 对 4 个朝向生成严格 32x48 硬边像素：[0]右后3/4, [1]右前3/4, [2]左前3/4, [3]左后3/4
            px_fl = pixelize_chibi_frame(raw_fl, 2, max_colors=32)
            px_bl = pixelize_chibi_frame(raw_bl, 3, max_colors=32)
            px_fr = ImageOps.mirror(px_fl)
            px_br = ImageOps.mirror(px_bl)
            for d_idx, frame in enumerate((px_br, px_fr, px_fl, px_bl)):
                sheet.alpha_composite(frame, (d_idx * 32, 0))
        elif src_path.exists():
            clean = ensure_transparent(Image.open(src_path))
            cols = split_columns_by_alpha(clean, 4)
            for d_idx, col_img in enumerate(cols):
                pixel_frame = pixelize_chibi_frame(col_img, d_idx, max_colors=32)
                sheet.alpha_composite(pixel_frame, (d_idx * 32, 0))
        else:
            continue
        sheet.save(CHIBI_OUT / f"{char_id}.png", optimize=True)
        chibi_imported.append(char_id)

    weapon_ids = build_weapons()
    build_review_sheets(chibi_imported, weapon_ids)
    if args.review_ids:
        sub_ids = [cid for cid in args.review_ids if cid in chibi_imported]
        if sub_ids:
            build_review_sheets(sub_ids, weapon_ids, out_name="pixel_review_batch.png", include_extra=False)
    print(f"纯正像素化完成: chibi(128x48)={chibi_imported}, weapons(24x40)={len(weapon_ids)}")


if __name__ == "__main__":
    main()
