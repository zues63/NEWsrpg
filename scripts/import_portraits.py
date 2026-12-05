"""将主角团高清全身立绘去白底并导入为立绘（standees）与高清头像（portraits）。"""
from collections import deque
from pathlib import Path
from PIL import Image, ImageEnhance, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SRC_DIR = Path(r"C:\迅雷下载\角色立绘")
STANDEE_DIR = ROOT / "assets" / "standees"
PORTRAIT_DIR = ROOT / "assets" / "portraits"

CHAR_MAP = {
    "艾伦·阿什福德.png": "shen",
    "罗兰·格雷沃德.png": "lu",
    "莉娅·里德.png": "tang",
    "伊莱亚斯·维尔.png": "wen",
    "塞德里克·维恩.png": "chi",
    "芬恩·洛克.png": "ruan",
    "阿尔德里克·霍桑.png": "su",
    "希尔维娅·阿什伍德.png": "ye",
    # 新增 9 位具名角色
    "赫伯特·铁沃德.png": "pei",
    "奥雷利乌斯·瓦伦.png": "qi",
    "收债队长.png": "captain",
    "港卫队长.png": "harbor_captain",
    "托马斯·贝克.png": "thomas",
    "维萨债官.png": "visa_officer",
    "玛莎大婶.png": "civilian_0",
    "哈罗德.png": "civilian_1",
    "托比.png": "civilian_2",
    # 新增 6 位通用兵种
    "通用兵种·剑士.png": "swordsman",
    "通用兵种·骑士.png": "knight",
    "通用兵种·弓手.png": "archer",
    "通用兵种·元素师.png": "mage",
    "通用兵种·神官.png": "cleric",
    "通用兵种·誓卫骑士.png": "oath",
}


def remove_white_bg(img: Image.Image, threshold: int = 242, feather: int = 18) -> Image.Image:
    """从图像四边泛洪去除纯白背景，保留角色内部高光并柔化边缘。"""
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r: int, g: int, b: int, a: int) -> bool:
        if a < 16:
            return True
        return r >= threshold and g >= threshold and b >= threshold and max(r, g, b) - min(r, g, b) <= 18

    visited = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(*px[x, y]):
                visited[idx] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(*px[x, y]):
                visited[idx] = 1
                q.append((x, y))

    bg_mask = bytearray(w * h)
    while q:
        cx, cy = q.popleft()
        bg_mask[cy * w + cx] = 1
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h:
                nidx = ny * w + nx
                if not visited[nidx] and is_bg(*px[nx, ny]):
                    visited[nidx] = 1
                    q.append((nx, ny))

    for y in range(h):
        for x in range(w):
            if bg_mask[y * w + x]:
                px[x, y] = (0, 0, 0, 0)

    # 清理被弓弦、披风、发丝、手臂围住的封闭纯白背景空洞（原画为复古暖色厚涂，不会出现纯死白）
    for y in range(h):
        for x in range(w):
            if bg_mask[y * w + x]:
                continue
            r, g, b, a = px[x, y]
            if a > 0 and r >= 248 and g >= 248 and b >= 248 and max(r, g, b) - min(r, g, b) <= 6:
                bg_mask[y * w + x] = 1
                px[x, y] = (0, 0, 0, 0)

    # 柔化紧邻透明背景的浅白锯齿边（1px 外缘）
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if bg_mask[y * w + x]:
                continue
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = (r + g + b) // 3
            if lum >= threshold - feather and max(r, g, b) - min(r, g, b) <= 24:
                touches_bg = (
                    bg_mask[y * w + (x - 1)]
                    or bg_mask[y * w + (x + 1)]
                    or bg_mask[(y - 1) * w + x]
                    or bg_mask[(y + 1) * w + x]
                )
                if touches_bg:
                    alpha_scale = max(0.0, min(1.0, (threshold - lum) / float(max(1, feather))))
                    px[x, y] = (r, g, b, int(a * alpha_scale))

    return rgba


def trim_ground_shadow(rgba: Image.Image) -> Image.Image:
    """裁掉脚底极淡的独立地面阴影（仅在底部 6% 区域过滤低饱和浅灰棕阴影）。"""
    w, h = rgba.size
    px = rgba.load()
    cutoff_y = int(h * 0.93)
    for y in range(cutoff_y, h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                lum = (r + g + b) // 3
                sat = max(r, g, b) - min(r, g, b)
                if lum > 145 and sat < 35:
                    px[x, y] = (0, 0, 0, 0)
    return rgba


def make_portrait(standee: Image.Image, size: int = 256) -> Image.Image:
    """从全身立绘顶部智能裁切头+肩正方形头像。"""
    bbox = standee.getbbox()
    if bbox:
        standee = standee.crop(bbox)
    w, h = standee.size
    # 取顶部 34% 高度区域，水平重心对齐头部（上半部 22% 的非透明像素质心）
    head_band = standee.crop((0, 0, w, max(1, int(h * 0.22))))
    hb = head_band.getbbox()
    head_cx = (hb[0] + hb[2]) * 0.5 if hb else w * 0.5

    crop_side = int(h * 0.36)
    crop_side = max(128, min(crop_side, w))
    left = int(round(head_cx - crop_side * 0.5))
    left = max(0, min(left, w - crop_side))
    top = max(0, int(h * 0.0) - int(crop_side * 0.04))

    canvas = Image.new("RGBA", (crop_side, crop_side), (0, 0, 0, 0))
    src_box = (left, max(0, top), min(w, left + crop_side), min(h, top + crop_side))
    paste_y = max(0, -top)
    canvas.paste(standee.crop(src_box), (0, paste_y))

    # 加上柔和的深暖色复古背底，避免透明头像在暗色框里边界不清
    bg = Image.new("RGBA", (size, size), (28, 22, 18, 255))
    resized = canvas.resize((size, size), Image.Resampling.LANCZOS)
    bg.alpha_composite(resized)
    return bg


def tint_emotion(portrait: Image.Image, emotion: str) -> Image.Image:
    """基于高清头像生成细微情绪氛围变体（待后续有专属三表情时可直接覆盖）。"""
    if emotion == "normal":
        return portrait
    rgb = portrait.convert("RGB")
    if emotion == "angry":
        rgb = ImageEnhance.Contrast(rgb).enhance(1.12)
        overlay = Image.new("RGB", rgb.size, (160, 42, 28))
        out = Image.blend(rgb, overlay, 0.14)
    else:  # sad
        rgb = ImageEnhance.Color(rgb).enhance(0.68)
        overlay = Image.new("RGB", rgb.size, (32, 54, 88))
        out = Image.blend(rgb, overlay, 0.18)
    return out.convert("RGBA")


def main() -> None:
    STANDEE_DIR.mkdir(parents=True, exist_ok=True)
    PORTRAIT_DIR.mkdir(parents=True, exist_ok=True)
    imported = []

    for filename, char_id in CHAR_MAP.items():
        src = SRC_DIR / filename
        if not src.exists():
            print(f"[SKIP] 未找到: {src}")
            continue
        raw = Image.open(src)
        clean = trim_ground_shadow(remove_white_bg(raw))
        bbox = clean.getbbox()
        if bbox:
            clean = clean.crop(bbox)

        # 保存高清透明底全身立绘（高度 768px）
        target_h = 768
        target_w = max(1, int(round(clean.width * (target_h / float(clean.height)))))
        standee = clean.resize((target_w, target_h), Image.Resampling.LANCZOS)
        standee.save(STANDEE_DIR / f"{char_id}.png", optimize=True)

        # 保存 256x256 高清头像（normal / angry / sad）
        base_portrait = make_portrait(clean, 256)
        for emo in ("normal", "angry", "sad"):
            tint_emotion(base_portrait, emo).save(PORTRAIT_DIR / f"{char_id}-{emo}.png", optimize=True)

        imported.append((char_id, f"{target_w}x{target_h}"))

    print(f"已导入 {len(imported)} 位主角团立绘与头像:", imported)


if __name__ == "__main__":
    main()
