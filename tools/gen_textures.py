# -*- coding: utf-8 -*-
"""
NEON RAIN / 霓虹雨夜 —— 程序化 PBR 贴图生成器
=================================================
全部贴图由可平铺周期值噪声 (lattice wrap) + fbm 生成, 固定 seed 可复现。
输出: assets/textures/*.png  (8bit, 无 16bit / 无异常色彩模式)
预览: tools/tex_preview.png

用法:
    python tools/gen_textures.py            # 生成全部
    python tools/gen_textures.py asphalt    # 只生成名字含 asphalt 的
"""
import os
import sys
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

# ---------------------------------------------------------------- paths
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "textures")
TOOLS = os.path.join(ROOT, "tools")
os.makedirs(OUT, exist_ok=True)
os.makedirs(TOOLS, exist_ok=True)

FONT_DIR = os.path.join(os.environ.get("WINDIR", "C:/Windows"), "Fonts")
FONT_BOLD = os.path.join(FONT_DIR, "msyhbd.ttc")
FONT_REG = os.path.join(FONT_DIR, "msyh.ttc")

REPORT = []          # (name, w, h, channels, bytes, mean_rgb, seam)
ONLY = None          # 过滤器


# ================================================================ noise
def rng(seed):
    return np.random.default_rng(int(seed))


def _smooth5(t):
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


def vnoise(size, freq, seed):
    """可平铺 (periodic) 值噪声, 双五次插值, 返回 [0,1]。size×size。"""
    freq = max(1, int(round(freq)))
    g = rng(seed).random((freq, freq))
    t = np.arange(size, dtype=np.float64) * (freq / float(size))
    i0 = np.floor(t).astype(np.int64) % freq
    i1 = (i0 + 1) % freq
    f = _smooth5(t - np.floor(t))
    a = np.take(np.take(g, i0, axis=0), i0, axis=1)
    b = np.take(np.take(g, i0, axis=0), i1, axis=1)
    c = np.take(np.take(g, i1, axis=0), i0, axis=1)
    d = np.take(np.take(g, i1, axis=0), i1, axis=1)
    fx = f[None, :]
    fy = f[:, None]
    ab = a + (b - a) * fx
    cd = c + (d - c) * fx
    return ab + (cd - ab) * fy


def vnoise2d(size, fx, fy, seed):
    """矩形晶格可平铺值噪声 (各向异性)。"""
    fx = max(1, int(round(fx)))
    fy = max(1, int(round(fy)))
    g = rng(seed).random((fy, fx))
    tx = np.arange(size, dtype=np.float64) * (fx / float(size))
    ty = np.arange(size, dtype=np.float64) * (fy / float(size))
    ix0 = np.floor(tx).astype(np.int64) % fx
    ix1 = (ix0 + 1) % fx
    iy0 = np.floor(ty).astype(np.int64) % fy
    iy1 = (iy0 + 1) % fy
    fxv = _smooth5(tx - np.floor(tx))
    fyv = _smooth5(ty - np.floor(ty))
    a = np.take(np.take(g, iy0, axis=0), ix0, axis=1)
    b = np.take(np.take(g, iy0, axis=0), ix1, axis=1)
    c = np.take(np.take(g, iy1, axis=0), ix0, axis=1)
    d = np.take(np.take(g, iy1, axis=0), ix1, axis=1)
    ab = a + (b - a) * fxv[None, :]
    cd = c + (d - c) * fxv[None, :]
    return ab + (cd - ab) * fyv[:, None]


def fbm(size, freq, octaves=5, seed=0, gain=0.5, lac=2.0):
    """分形噪声, 均值约 0.5, 范围约 [0,1]。"""
    total = np.zeros((size, size), dtype=np.float64)
    amp, norm, f = 1.0, 0.0, float(freq)
    for i in range(octaves):
        total += amp * vnoise(size, min(f, size), seed + i * 7919)
        norm += amp
        amp *= gain
        f *= lac
    return total / norm


def norm01(a, lo=0.0, hi=1.0):
    mn, mx = float(a.min()), float(a.max())
    if mx - mn < 1e-9:
        return np.full_like(a, 0.5)
    return lo + (a - mn) / (mx - mn) * (hi - lo)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0 + 1e-12), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def lerp(a, b, t):
    return a + (b - a) * t


def blur(a, passes=1):
    """可平铺 box 模糊 (保留 wrapping)。"""
    for _ in range(passes):
        a = (np.roll(a, 1, 0) + np.roll(a, -1, 0)
             + np.roll(a, 1, 1) + np.roll(a, -1, 1) + a * 2.0) / 6.0
    return a


def sample_wrap(img, x, y):
    """双线性采样 (周期包裹)。支持 2D 数组。"""
    h, w = img.shape
    x0 = np.floor(x).astype(np.int64)
    y0 = np.floor(y).astype(np.int64)
    fx = x - x0
    fy = y - y0
    x0 %= w
    y0 %= h
    x1 = (x0 + 1) % w
    y1 = (y0 + 1) % h
    return (img[y0, x0] * (1 - fx) * (1 - fy) + img[y0, x1] * fx * (1 - fy)
            + img[y1, x0] * (1 - fx) * fy + img[y1, x1] * fx * fy)


def aniso(size, fx, fy, octaves, seed, gain=0.5, lac=2.0):
    """各向异性 fbm: fx/fy 为横向/纵向晶格频率 (整数, 决定拉伸方向)。"""
    total = np.zeros((size, size), dtype=np.float64)
    amp, norm = 1.0, 0.0
    ax, ay = float(fx), float(fy)
    for i in range(octaves):
        total += amp * vnoise2d(size, min(ax, size), min(ay, size), seed + i * 6151)
        norm += amp
        amp *= gain
        ax *= lac
        ay *= lac
    return total / norm


def worley(size, cells, seed, jitter=1.0):
    """可平铺 Worley/cellular 噪声, 返回 (F1, F2) 像素距离。"""
    r = rng(seed)
    pts = 0.5 + (r.random((cells, cells, 2)) - 0.5) * jitter
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float64)
    step = size / float(cells)
    cx = xx / step
    cy = yy / step
    ix = np.floor(cx).astype(np.int64)
    iy = np.floor(cy).astype(np.int64)
    f1 = np.full((size, size), 1e9)
    f2 = np.full((size, size), 1e9)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            gx = (ix + ox) % cells
            gy = (iy + oy) % cells
            px = (ix + ox + pts[gy, gx, 0]) * step
            py = (iy + oy + pts[gy, gx, 1]) * step
            d = np.sqrt((xx - px) ** 2 + (yy - py) ** 2)
            m1 = d < f1
            f2 = np.where(m1, f1, np.minimum(f2, d))
            f1 = np.where(m1, d, f1)
    return f1, f2


def crack_network(size, cells, seed, width=1.6, warp_px=18.0, cover=0.55):
    """多边形 (Voronoi 边) 裂纹网络, 边缘细、有断点。"""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float64)
    wx = (fbm(size, 5, 2, seed + 3) - 0.5) * warp_px
    wy = (fbm(size, 5, 2, seed + 7) - 0.5) * warp_px
    # 用扭曲后的坐标做距离场: 将点阵坐标反向偏移
    f1, f2 = worley(size, cells, seed)
    edge = f2 - f1
    crack = smoothstep(width * 2.2, width * 0.35, edge)
    # 断点: 部分区域不出裂缝
    brk = smoothstep(0.5 - cover * 0.5, 0.5 + 0.08, fbm(size, 4, 3, seed + 11))
    crack *= brk
    crack = np.maximum(crack, 0.0)
    # 轻微扭曲让边缘不规则
    src = crack
    crack = sample_wrap(src, xx + wx, yy + wy)
    return np.clip(crack, 0, 1)


def ridge_lines(size, freq, seed, thresh=0.97, warp_px=0.0, octaves=3, sharp=0.012):
    """脊状噪声提取的裂纹网络 (细线)。"""
    base = fbm(size, freq, octaves, seed)
    if warp_px > 0:
        wx = fbm(size, max(2, freq // 2), 2, seed + 911)
        wy = fbm(size, max(2, freq // 2), 2, seed + 1733)
        yy, xx = np.mgrid[0:size, 0:size].astype(np.float64)
        base = sample_wrap(base, xx + (wx - 0.5) * warp_px,
                           yy + (wy - 0.5) * warp_px)
    r = 1.0 - np.abs(base * 2.0 - 1.0)
    return smoothstep(thresh, min(1.0, thresh + sharp), r)


def radial_dist(size, cx, cy):
    """到 (cx,cy) 的周期距离场。"""
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float64)
    dx = np.abs(xx - cx)
    dy = np.abs(yy - cy)
    dx = np.minimum(dx, size - dx)
    dy = np.minimum(dy, size - dy)
    return np.sqrt(dx * dx + dy * dy)


def noise_streaks(size, seed, freq_x=40, freq_y=3, power=2.0, vertical=True):
    """竖/横条纹 (雨痕, 水痕)。返回 [0,1]。"""
    n1 = fbm(size, freq_x, 3, seed)
    if vertical:
        col = n1[0, :]                                   # 随 x 变化
        col = (col - col.min()) / (np.ptp(col) + 1e-9)
        col = col ** power
        mod = smoothstep(0.25, 0.85, fbm(size, freq_y, 3, seed + 5))
        return mod * col[None, :]
    row = n1[:, 0]
    row = (row - row.min()) / (np.ptp(row) + 1e-9)
    row = row ** power
    mod = smoothstep(0.25, 0.85, fbm(size, freq_y, 3, seed + 5))
    return mod * row[:, None]


def normal_from_height(h, strength=8.0):
    """高度场 -> OpenGL 法线 (R=+X, G=+Y向上, B=+Z)。返回 [0,1] RGB。"""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
    nx = -dx * strength
    ny = dy * strength           # 行向下, OpenGL +Y 向上
    nz = np.ones_like(h)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz)
    nx /= ln
    ny /= ln
    nz /= ln
    out = np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, nz * 0.5 + 0.5], -1)
    return out


def ramp(t, stops):
    """多段色带。stops = [(pos, (r,g,b)), ...]"""
    t = np.clip(t, 0.0, 1.0)
    out = np.zeros(t.shape + (3,), dtype=np.float64)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        m = (t >= p0) & (t <= p1)
        k = np.clip((t - p0) / (p1 - p0 + 1e-9), 0, 1)
        for ch in range(3):
            out[..., ch][m] = c0[ch] + (c1[ch] - c0[ch]) * k[m]
    out[t <= stops[0][0]] = stops[0][1]
    out[t >= stops[-1][0]] = stops[-1][1]
    return out


# ================================================================ io
def line_mask_wrap(w, h, segments, width=1, blur_px=0):
    """在 w×h 画布上画线段 (9 向平移保证平铺), 返回 [0,1] 遮罩。"""
    img = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(img)
    offs = [(0, 0), (w, 0), (-w, 0), (0, h), (0, -h),
            (w, h), (-w, -h), (w, -h), (-w, h)]
    for ox, oy in offs:
        for pts in segments:
            dr.line([(x + ox, y + oy) for (x, y) in pts], fill=255,
                    width=int(width), joint="curve")
    arr = np.array(img, dtype=np.float64) / 255.0
    if blur_px > 0:
        arr = np.array(Image.fromarray((arr * 255).astype(np.uint8))
                       .filter(ImageFilter.GaussianBlur(blur_px)), dtype=np.float64) / 255.0
    return arr


def rect_fbm(w, h, freq, octaves, seed):
    """非正方形区域的可平铺噪声 (w,h 均为 2 的幂)。"""
    base_size = max(w, h)
    base = fbm(base_size, freq, octaves, seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float64)
    return sample_wrap(base, xx * (base_size / float(w)), yy * (base_size / float(h)))


def _finish(a):
    return np.clip(a, 0.0, 1.0)


def save_rgb(name, arr, min_val=0.0):
    a = _finish(arr)
    if min_val > 0:
        a = np.maximum(a, min_val)
    u8 = (a * 255.0 + 0.5).astype(np.uint8)
    path = os.path.join(OUT, name)
    Image.fromarray(u8, "RGB").save(path, optimize=True)
    _record(name, a, u8)


def save_gray(name, arr, min_val=0.0):
    a = _finish(arr)
    if min_val > 0:
        a = np.maximum(a, min_val)
    u8 = (a * 255.0 + 0.5).astype(np.uint8)
    path = os.path.join(OUT, name)
    Image.fromarray(u8, "L").save(path, optimize=True)
    _record(name, a, u8)


def save_rgba(name, rgb, alpha):
    a = _finish(rgb)
    al = _finish(alpha)
    u8 = (a * 255.0 + 0.5).astype(np.uint8)
    u8a = (al * 255.0 + 0.5).astype(np.uint8)
    rgba = np.dstack([u8, u8a])
    path = os.path.join(OUT, name)
    Image.fromarray(rgba, "RGBA").save(path, optimize=True)
    _record(name, a, u8, alpha=al)


def save_orm(name, ao, rough, metal):
    rgb = np.stack([np.clip(ao, 0, 1), np.clip(rough, 0, 1), np.clip(metal, 0, 1)], -1)
    u8 = (rgb * 255.0 + 0.5).astype(np.uint8)
    path = os.path.join(OUT, name)
    Image.fromarray(u8, "RGB").save(path, optimize=True)
    _record(name, rgb, u8, is_orm=True)


def _record(name, arr, u8, alpha=None, is_orm=False):
    h, w = arr.shape[:2]
    ch = 4 if alpha is not None else (1 if arr.ndim == 2 else 3)

    def _sdiff(k):
        return float(np.abs(arr[:, 0] - arr[:, k]).mean()) if arr.ndim == 2 \
            else float(np.abs(arr[:, 0, :] - arr[:, k, :]).mean())

    seam_x = _sdiff(-1)
    seam_y = float(np.abs(arr[0, :] - arr[-1, :]).mean()) if arr.ndim == 2 \
        else float(np.abs(arr[0, :, :] - arr[-1, :, :]).mean())
    # 与相邻像素正常差异比较: 比值 ~1 表示接缝不可辨
    if arr.ndim == 2:
        step_x = float(np.abs(arr[:, :-1] - arr[:, 1:]).mean())
        step_y = float(np.abs(arr[:-1, :] - arr[1:, :]).mean())
    else:
        step_x = float(np.abs(arr[:, :-1, :] - arr[:, 1:, :]).mean())
        step_y = float(np.abs(arr[:-1, :, :] - arr[1:, :, :]).mean())
    ratio_x = seam_x / (step_x + 1e-6)
    ratio_y = seam_y / (step_y + 1e-6)
    means = [float(arr[..., c].mean()) for c in range(arr.shape[2])] if arr.ndim == 3 else [float(arr.mean())]
    size = os.path.getsize(os.path.join(OUT, name))
    REPORT.append({
        "name": name, "w": w, "h": h, "ch": ch, "bytes": size,
        "means": means, "seam_x": seam_x, "seam_y": seam_y,
        "ratio_x": ratio_x, "ratio_y": ratio_y,
        "min": float(arr.min()), "max": float(arr.max()),
        "mode": "ORM" if is_orm else "",
    })


# ================================================================ shared layers
def concrete_layers(size=1024, seed=2000, dirt_band=True):
    """旧混凝土: 返回 albedo(height 用) 相关层。"""
    mid = fbm(size, 10, 5, seed)
    fine = fbm(size, 150, 3, seed + 11)
    grit = 0.6 * vnoise(size, 460, seed + 18) + 0.4 * vnoise(size, 260, seed + 19)
    pores = smoothstep(0.885, 0.965, vnoise(size, 300, seed + 12))
    pores = np.maximum(pores, smoothstep(0.93, 0.99, vnoise(size, 512, seed + 20)) * 0.8)
    pores = blur(pores, 1)
    streaks = noise_streaks(size, seed + 13, freq_x=96, freq_y=3, power=3.0)
    streaks *= smoothstep(0.15, 0.75, fbm(size, 4, 3, seed + 14))
    stains = smoothstep(0.55, 0.73, blur(fbm(size, 13, 4, seed + 15), 1))
    chips = smoothstep(0.78, 0.86, fbm(size, 26, 3, seed + 16))
    chips *= smoothstep(0.4, 0.9, fbm(size, 3, 3, seed + 17))

    # 模板缝: 每 512px 一条 (位于 256/768, 避开平铺边界)
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float64)
    dxs = np.abs((xx % 512) - 256)
    dys = np.abs((yy % 512) - 256)
    seams = np.maximum(smoothstep(2.6, 0.4, dxs), smoothstep(2.6, 0.4, dys))
    seams = blur(seams, 1)
    # 对拉螺栓孔
    holes = np.zeros((size, size))
    for cx in (256, 768):
        for cy in (256, 768):
            holes = np.maximum(holes, smoothstep(4.6, 1.2, radial_dist(size, cx, cy)))
    # 每块模板的轻微色差
    pr = rng(seed + 99).normal(0.0, 0.035, (2, 2))
    panel = pr[(yy // 512).astype(int) % 2, (xx // 512).astype(int) % 2]
    panel = blur(panel, 3)

    grime = 1.0
    if dirt_band:
        yy1 = np.mgrid[0:size, 0:size][0] / float(size)
        band = np.exp(-((yy1 - 0.80) / 0.09) ** 2)
        grime = 1.0 - 0.32 * band * (0.4 + 0.6 * mid)
    return dict(mid=mid, fine=fine, grit=grit, pores=pores, streaks=streaks,
                stains=stains, chips=chips, seams=seams, holes=holes,
                panel=panel, grime=grime)


# ================================================================ asphalt
def build_asphalt():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    fine = fbm(S, 128, 3, 1001)
    grain = fbm(S, 400, 2, 1002)
    mid = fbm(S, 14, 4, 1003)
    speck = vnoise(S, 512, 1005)
    stone = 0.55 * vnoise(S, 220, 1006) + 0.45 * vnoise(S, 420, 1007)
    agg = smoothstep(0.30, 0.78, stone)

    crack = crack_network(S, 5, 1010, width=1.7, warp_px=18, cover=0.55)
    alli = crack_network(S, 15, 1012, width=1.2, warp_px=10, cover=0.30)
    alli *= smoothstep(0.52, 0.72, fbm(S, 4, 3, 1013))
    crack = np.maximum(crack, alli * 0.85)
    hair = ridge_lines(S, 30, 1014, 0.9925, 30, 2, sharp=0.004) * 0.4
    crack = np.clip(crack + hair * (1 - crack), 0, 1)

    # 补丁缝 (横向 y≈0.31, 纵向 x≈0.72)
    wobx = (fbm(S, 3, 3, 1021)[0, :] - 0.5) * 16
    woby = (fbm(S, 3, 3, 1022)[:, 0] - 0.5) * 16
    d_h = np.abs(yy - (int(S * 0.31) + wobx[None, :]))
    seam_h = smoothstep(2.6, 0.5, d_h)
    d_v = np.abs(xx - (int(S * 0.72) + woby[:, None]))
    seam_v = smoothstep(2.6, 0.5, d_v)
    seam = np.maximum(seam_h, seam_v)

    patch = (yy > int(S * 0.31)) & (xx > int(S * 0.72))
    patch = blur(patch.astype(np.float64), 1)

    wet = smoothstep(0.60, 0.73, fbm(S, 7, 3, 1031))
    wet = np.maximum(wet, seam * 0.7)
    wet = np.maximum(wet, smoothstep(0.70, 0.80, blur(fbm(S, 5, 3, 1032), 2)) * 0.8)
    wet = blur(wet, 1)
    oil = smoothstep(0.66, 0.78, blur(fbm(S, 9, 3, 1041), 2)) * (1 - wet)

    h = 0.34 * fine + 0.46 * (agg - 0.5) + 0.18 * mid
    h += 0.05 * (speck - 0.5)
    h -= 0.42 * crack
    h += 0.08 * seam
    h *= (1.0 - 0.85 * wet)
    h += 0.05 * (1.0 - wet) * (fine - 0.5)

    # 颜色
    base = np.array([0.162, 0.176, 0.201])
    shade = (0.88 + 0.26 * (mid - 0.5) * 2.0 + 0.38 * (agg - 0.5) + 0.10 * (grain - 0.5))
    shade *= (1.0 - 0.07 * patch)
    alb = base[None, None, :] * shade[..., None]
    alb[..., 2] *= 1.07
    alb[..., 0] *= 0.96
    # 砂粒高光点
    glint = smoothstep(0.80, 0.97, stone) * (1 - wet) * 0.35
    alb += glint[..., None] * np.array([0.16, 0.16, 0.165])
    alb *= (1.0 - 0.55 * crack[..., None])
    alb *= (1.0 - 0.42 * oil[..., None])
    alb *= (1.0 - 0.26 * wet[..., None])
    alb[..., 2] += 0.022 * wet + 0.012 * oil

    # ORM
    rough = 0.76 - 0.16 * (mid - 0.5) * 2.0 + 0.10 * (agg - 0.5)
    rough = np.clip(rough, 0.35, 0.86)
    rough = lerp(rough, 0.075, wet)
    rough = lerp(rough, 0.22, oil)
    rough = np.maximum(rough, 0.50 * crack)
    metal = 0.05 + 0.02 * (fine - 0.5) - 0.02 * wet
    ao = 1.0 - 0.34 * crack - 0.08 * seam - 0.10 * (1 - agg)
    ao = np.clip(ao, 0.62, 1.0)

    save_rgb("asphalt_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("asphalt_normal.png", normal_from_height(h, 22.0))
    save_orm("asphalt_orm.png", ao, rough, metal)


# ================================================================ puddle
def build_puddle():
    S = 512
    big = fbm(S, 3, 4, 3001)
    mid = fbm(S, 7, 3, 3002)
    warp = fbm(S, 4, 3, 3003)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    v = sample_wrap(big, xx + (warp - 0.5) * 120, yy + (warp - 0.5) * 120)
    v = 0.7 * v + 0.3 * mid
    mask = smoothstep(0.545, 0.68, v)
    mask = np.maximum(mask, smoothstep(0.66, 0.78, fbm(S, 9, 3, 3004)) * 0.45)
    mask = np.maximum(mask, smoothstep(0.66, 0.79, fbm(S, 5, 3, 3008)) * 0.35)
    mask = blur(mask, 4)
    save_gray("puddle_mask.png", np.clip(mask, 0, 1))

    # 涟漪法线
    h = np.zeros((S, S))
    r = rng(3005)
    for i in range(9):
        kx = int(r.integers(3, 9)) * (1 if r.random() > 0.5 else -1)
        ky = int(r.integers(3, 9)) * (1 if r.random() > 0.5 else -1)
        amp = 0.35 / (abs(kx) + abs(ky))
        h += amp * np.sin(2 * np.pi * (kx * xx + ky * yy) / S + r.random() * 6.283)
    h += 0.22 * (fbm(S, 30, 3, 3006) - 0.5)
    h += 0.18 * (aniso(S, 60, 18, 2, 3007) - 0.5)
    h *= 4.0
    h = blur(h, 1)
    nrm = normal_from_height(h, 7.0)
    nrm[..., 0] *= 0.96
    nrm[..., 1] *= 0.98
    nrm[..., 2] = np.clip(nrm[..., 2] * 1.02, 0, 1)
    tint = np.array([0.86, 0.90, 1.0])
    nrm = 0.5 + (nrm - 0.5) * tint
    save_rgb("puddle_normal.png", nrm)


# ================================================================ concrete
def build_concrete():
    S = 1024
    L = concrete_layers(S, 2000)
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)

    h = 0.40 * L["mid"] + 0.20 * L["fine"] + 0.16 * (L["grit"] - 0.5)
    h += 0.05 * (vnoise(S, 512, 2020) - 0.5)
    h -= 0.26 * L["pores"] + 0.16 * L["chips"]
    h -= 0.30 * L["seams"] + 0.22 * L["holes"]
    h -= 0.12 * L["streaks"]

    base = np.array([0.360, 0.352, 0.332])
    shade = 0.82 + 0.30 * (L["mid"] - 0.5) * 2.0 + 0.16 * (L["fine"] - 0.5)
    shade += 0.35 * (L["grit"] - 0.5)
    alb = base[None, None, :] * shade[..., None]
    alb *= (1.0 + L["panel"])[..., None]
    alb *= L["grime"][..., None]
    alb *= (1.0 - 0.40 * L["stains"][..., None])
    alb *= (1.0 - 0.50 * L["pores"][..., None])
    alb *= (1.0 - 0.30 * L["streaks"][..., None])
    alb *= (1.0 - 0.30 * L["chips"][..., None])
    alb *= (1.0 - 0.34 * L["seams"][..., None])
    alb *= (1.0 - 0.24 * L["holes"][..., None])
    alb[..., 2] *= 1.03
    # 湿润水痕偏冷
    alb[..., 2] += 0.028 * L["streaks"]
    # 内部轻微色斑
    alb += (fbm(S, 3, 3, 2010)[..., None] - 0.5) * 0.045

    rough = 0.88 - 0.10 * (L["mid"] - 0.5) - 0.12 * L["streaks"]
    rough = np.maximum(rough, 0.70 + 0.10 * L["chips"])
    rough = np.minimum(rough, 0.96)
    rough = np.where(L["pores"] > 0.5, 0.94, rough)
    metal = np.full((S, S), 0.02)
    ao = 1.0 - 0.22 * L["streaks"] - 0.30 * L["seams"] - 0.35 * L["holes"] - 0.25 * L["pores"]
    ao = np.clip(ao, 0.6, 1.0)

    save_rgb("concrete_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("concrete_normal.png", normal_from_height(h, 22.0))
    save_orm("concrete_orm.png", ao, rough, metal)


# ================================================================ metal
def build_metal():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    peel = fbm(S, 110, 3, 4001)            # 橘皮漆面
    paint = fbm(S, 5, 4, 4002)             # 大块漆色差
    grain = fbm(S, 320, 2, 4003)
    # 直线划痕 (随机方向, 9 向平移平铺)
    sr = rng(4004)
    segs = []
    for _ in range(52):
        x0, y0 = sr.random() * S, sr.random() * S
        ang = sr.normal(0.0, 0.14) if sr.random() > 0.22 else sr.normal(1.5708, 0.1)
        ln = sr.uniform(25, 190)
        segs.append([(x0, y0), (x0 + ln * math.cos(ang), y0 + ln * math.sin(ang))])
    scratch = line_mask_wrap(S, S, segs, 1, blur_px=0.7)
    scratch = np.clip(scratch, 0, 1) * 0.8
    scratch_h = aniso(S, 3, 220, 2, 4005)
    scratch_h = smoothstep(0.988, 0.9985, scratch_h) * 0.45
    scratches = np.clip(scratch + scratch_h, 0, 1)

    # 钢板拼缝 (512 网格, 位于 256/768)
    dxs = np.abs((xx % 512) - 256)
    dys = np.abs((yy % 512) - 256)
    seams = np.maximum(smoothstep(2.4, 0.4, dxs), smoothstep(2.4, 0.4, dys))

    # 铆钉阵列 (128 间距, 正好落在拼缝上)
    rr = 7.5
    gx = ((xx + rr) % 128) - rr
    gy = ((yy + rr) % 128) - rr
    d = np.sqrt(gx * gx + gy * gy)
    rivet = smoothstep(rr + 1.0, rr - 3.0, d)
    rivet_ring = (smoothstep(10.5, 7.0, d) - smoothstep(7.0, 4.5, d)) * 0.9
    near_seam = np.maximum(smoothstep(70, 0, dxs), smoothstep(70, 0, dys))
    rivet *= near_seam
    rivet_ring *= near_seam

    # 掉漆 (小、硬边、集中在拼缝与铆钉附近)
    chip = smoothstep(0.705, 0.745, fbm(S, 20, 4, 4011))
    chip *= smoothstep(0.25, 0.85, fbm(S, 4, 3, 4012))
    chip *= (0.30 + 0.70 * np.maximum(near_seam, rivet_ring))
    chip = np.maximum(chip, smoothstep(0.775, 0.81, fbm(S, 9, 3, 4013)) * 0.7)
    chip = blur(chip, 1)
    chip_edge = np.clip(smoothstep(0.05, 0.35, chip) - smoothstep(0.35, 0.75, chip) * 0.4, 0, 1)

    streaks = noise_streaks(S, 4014, 90, 2, 2.8)
    streaks *= smoothstep(0.15, 0.8, fbm(S, 4, 3, 4015))

    h = 0.10 * peel + 0.15 * (paint - 0.5) + 0.05 * grain
    h += 0.55 * rivet
    h += 0.04 * (vnoise(S, 420, 4020) - 0.5)
    h -= 0.26 * scratches
    h -= 0.34 * seams
    h -= 0.06 * chip
    h -= 0.10 * streaks

    base = np.array([0.150, 0.190, 0.232])
    shade = 0.88 + 0.13 * (peel - 0.5) * 2.0 + 0.20 * (paint - 0.5) + 0.05 * (grain - 0.5)
    alb = base[None, None, :] * shade[..., None]
    alb *= (1.0 - 0.26 * streaks[..., None])
    alb += 0.08 * rivet[..., None] * np.array([0.85, 0.92, 1.0])
    alb *= (1.0 - 0.30 * rivet_ring[..., None])
    alb *= (1.0 - 0.25 * seams[..., None])
    alb += 0.13 * scratches[..., None] * np.array([0.9, 0.95, 1.0])

    # 锈
    rn = np.clip(0.45 * fbm(S, 30, 3, 4030) + 0.55 * peel, 0, 1)
    rust_col = ramp(rn, [(0.0, (0.135, 0.062, 0.036)), (0.45, (0.30, 0.125, 0.055)),
                         (0.75, (0.44, 0.21, 0.085)), (1.0, (0.20, 0.10, 0.06))])
    rust_col *= (1.0 - 0.35 * chip_edge[..., None])
    alb = lerp(alb, rust_col, chip[..., None])
    # 轻微污垢
    alb *= (1.0 - 0.10 * smoothstep(0.5, 0.85, paint)[..., None])

    rough = 0.40 - 0.08 * (peel - 0.5) + 0.05 * (grain - 0.5)
    rough = lerp(rough, 0.24, scratches * 0.5)
    rough = lerp(rough, 0.88, chip)
    rough = lerp(rough, 0.30, rivet * 0.6)
    rough = lerp(rough, 0.26, streaks * 0.35)
    rough = np.clip(rough, 0.25, 0.62)
    metal = 0.82 + 0.08 * (paint - 0.5) - 0.40 * chip
    metal = np.clip(metal, 0.42, 0.9)
    ao = 1.0 - 0.25 * seams - 0.30 * rivet_ring - 0.06 * streaks - 0.05 * chip
    ao = np.clip(ao, 0.65, 1.0)

    save_rgb("metal_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("metal_normal.png", normal_from_height(h, 30.0))
    save_orm("metal_orm.png", ao, rough, metal)


# ================================================================ rust
def build_rust():
    S = 1024
    big = fbm(S, 4, 4, 5001)
    mid = fbm(S, 16, 4, 5002)
    fine = fbm(S, 90, 3, 5003)
    f1, f2 = worley(S, 13, 5004)
    edge = f2 - f1
    rim = smoothstep(4.2, 0.7, edge)              # 薄边缘
    rim *= smoothstep(0.30, 0.62, fbm(S, 5, 3, 5015))
    plate = smoothstep(0.0, 26.0, edge)           # 剥落块内部略高
    f1b, f2b = worley(S, 34, 5014)
    rim2 = smoothstep(2.0, 0.2, f2b - f1b) * 0.35
    rim2 *= smoothstep(0.4, 0.7, fbm(S, 3, 3, 5016))
    pit = smoothstep(0.80, 0.94, fbm(S, 240, 2, 5006))
    pit *= (1 - plate * 0.5)
    warp = fbm(S, 5, 3, 5005)

    h = 0.42 * plate + 0.26 * mid + 0.10 * fine
    h -= 0.22 * rim + 0.10 * rim2 + 0.10 * pit
    h += 0.05 * (big - 0.5)

    col = ramp(np.clip(0.30 * big + 0.42 * mid + 0.05 * plate + 0.23 * fine, 0, 1), [
        (0.00, (0.105, 0.052, 0.034)),
        (0.30, (0.230, 0.095, 0.042)),
        (0.55, (0.360, 0.158, 0.062)),
        (0.74, (0.470, 0.232, 0.095)),
        (0.90, (0.275, 0.130, 0.065)),
        (1.00, (0.130, 0.070, 0.042)),
    ])
    alb = col
    alb *= (1.0 - 0.10 * rim[..., None])
    alb *= (1.0 - 0.04 * rim2[..., None])
    alb *= (0.78 + 0.44 * big[..., None])
    alb *= (1.0 - 0.28 * pit[..., None])
    alb *= (0.86 + 0.28 * blur(fbm(S, 26, 3, 5017), 1)[..., None])
    alb += 0.035 * (fine[..., None] - 0.5)
    # 残留油漆斑 (脏灰)
    paint = smoothstep(0.785, 0.845, fbm(S, 7, 3, 5007)) * (1 - plate * 0.8)
    paint = blur(paint, 1)
    alb = lerp(alb, np.array([0.150, 0.145, 0.135])[None, None, :], (paint * 0.7)[..., None])

    rough = 0.90 - 0.05 * (mid - 0.5) + 0.03 * (fine - 0.5)
    rough = lerp(rough, 0.94, rim)
    rough = lerp(rough, 0.62, paint)
    rough = np.clip(rough, 0.78, 0.97)
    metal = 0.25 + 0.12 * plate - 0.08 * pit - 0.12 * paint
    metal = np.clip(metal, 0.08, 0.36)
    ao = 1.0 - 0.28 * pit - 0.26 * rim - 0.10 * rim2
    ao = np.clip(ao, 0.62, 1.0)

    save_rgb("rust_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("rust_normal.png", normal_from_height(h, 14.0))
    save_orm("rust_orm.png", ao, rough, metal)


# ================================================================ brick
def build_brick():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    bw, bh = 128, 64
    row = (yy // bh).astype(np.int64) % 16
    off = (row % 2) * (bw // 2)
    col = ((xx + off) // bw).astype(np.int64) % 8
    fx = (xx + off) % bw
    fy = yy % bh

    wob = (fbm(S, 140, 2, 6001) - 0.5) * 5.0
    dx = np.minimum(np.abs(fx - 0), np.abs(fx - bw)) + wob
    dy = np.abs(fy - bh) + wob
    dx = np.minimum(dx, np.abs(fx - bw))
    m = np.minimum(np.minimum(fx, bw - fx), np.minimum(fy, bh - fy)) + wob
    mortar = smoothstep(4.6, 2.0, m)
    bevel = smoothstep(1.5, 13.0, m)

    tint = rng(6002).normal(0.0, 1.0, (16, 8))
    btint = tint[row, col]
    surf = fbm(S, 60, 4, 6003)
    fine = fbm(S, 260, 2, 6004)
    sand = vnoise(S, 480, 6005)

    # 缺角
    corner = np.sqrt(np.minimum(fx, bw - fx) ** 2 + np.minimum(fy, bh - fy) ** 2)
    chip_n = fbm(S, 30, 3, 6006)
    chip = smoothstep(11.0, 3.0, corner) * smoothstep(0.55, 0.78, chip_n)

    # 修补区 (与砖缝对齐, 硬边)
    patch = ((xx >= 384) & (xx < 640) & (yy >= 448) & (yy < 640)).astype(np.float64)

    streaks = noise_streaks(S, 6007, 40, 3, 2.2)
    grime = smoothstep(0.45, 0.72, blur(fbm(S, 6, 4, 6008), 2))
    grime = 1.0 - 0.35 * grime

    h = 0.48 * bevel + 0.30 * (surf - 0.5) + 0.10 * (fine - 0.5)
    h += 0.06 * (sand - 0.5)
    h -= 0.42 * mortar
    h -= 0.18 * chip
    h -= 0.10 * np.clip(1 - patch, 0, 1) * 0.0

    brick_col = np.array([0.235, 0.135, 0.108])
    shade = 0.86 + 0.16 * btint + 0.22 * (surf - 0.5) + 0.10 * (fine - 0.5)
    alb_b = brick_col[None, None, :] * shade[..., None]
    # 色相差异 (有的偏橙, 有的偏灰)
    hue = rng(6011).normal(0.0, 1.0, (16, 8))[row, col]
    alb_b[..., 0] *= (1.0 + 0.10 * hue)
    alb_b[..., 1] *= (1.0 + 0.06 * hue)
    alb_b[..., 2] *= (1.0 + 0.04 * hue)
    # 少量更深的过火砖
    dark_b = smoothstep(1.0, 1.7, btint)
    alb_b *= (1.0 - 0.30 * dark_b[..., None])
    alb_b += 0.05 * (sand[..., None] - 0.5) * np.array([1.0, 0.9, 0.8])
    # 修补的新砖偏黄
    alb_b = lerp(alb_b, np.array([0.315, 0.205, 0.150])[None, None, :]
                 * (0.9 + 0.2 * surf[..., None]), patch[..., None] * 0.8)

    mortar_col = np.array([0.205, 0.198, 0.180])
    alb_m = mortar_col[None, None, :] * (0.75 + 0.40 * surf[..., None])
    alb_m = lerp(alb_m, np.array([0.33, 0.30, 0.26])[None, None, :], (patch * 0.55)[..., None])
    alb = lerp(alb_b, alb_m, mortar[..., None])
    alb *= grime[..., None]
    alb *= (1.0 - 0.25 * streaks[..., None])
    alb *= (1.0 - 0.35 * chip[..., None])
    alb *= (1.0 - 0.20 * (1 - bevel)[..., None] * (1 - mortar[..., None]))
    # 小麻点
    alb *= (1.0 - 0.35 * smoothstep(0.93, 0.985, vnoise(S, 500, 6012))[..., None])

    rough = 0.80 + 0.06 * (surf - 0.5) + 0.03 * (fine - 0.5)
    rough = lerp(rough, 0.95, mortar)
    rough = lerp(rough, 0.88, chip)
    rough = np.clip(rough, 0.72, 0.96)
    metal = np.zeros((S, S))
    ao = 1.0 - 0.45 * mortar - 0.20 * chip - 0.08 * (1 - bevel)
    ao = np.clip(ao, 0.6, 1.0)

    save_rgb("brick_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("brick_normal.png", normal_from_height(h, 15.0))
    save_orm("brick_orm.png", ao, rough, metal)


# ================================================================ tile
def build_tile():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    cs = 128
    fx = xx % cs
    fy = yy % cs
    cellx = (xx // cs).astype(np.int64) % 8
    celly = (yy // cs).astype(np.int64) % 8

    m = np.minimum(np.minimum(fx, cs - fx), np.minimum(fy, cs - fy))
    grout = smoothstep(4.6, 1.8, m)
    bevel = smoothstep(1.0, 11.0, m)

    tint = rng(7001).normal(0.0, 1.0, (8, 8))
    tt = tint[celly, cellx]
    surf = fbm(S, 40, 4, 7002)
    fine = fbm(S, 300, 2, 7003)

    # 裂缝
    sr = rng(7004)
    segs = []
    for _ in range(4):
        x0, y0 = sr.random() * S, sr.random() * S
        pts = [(x0, y0)]
        ang = sr.uniform(0, 6.28)
        for k in range(5):
            ang += sr.normal(0, 0.35)
            x0 += math.cos(ang) * sr.uniform(35, 95)
            y0 += math.sin(ang) * sr.uniform(35, 95)
            pts.append((x0, y0))
        segs.append(pts)
    crack = line_mask_wrap(S, S, segs, 2, blur_px=0.6)
    crack = np.clip(crack * 0.95, 0, 1)

    # 缺角
    chips = np.zeros((S, S))
    for (ci, cj) in [(1, 2), (4, 6), (6, 1), (2, 5)]:
        cx = ci * cs + (cs if sr.random() > 0.5 else 0)
        cy = cj * cs + (cs if sr.random() > 0.5 else 0)
        chips = np.maximum(chips, smoothstep(34.0, 14.0, radial_dist(S, cx, cy))
                          * smoothstep(0.35, 0.6, fbm(S, 20, 3, 7005 + ci)))

    # 黄污渍 + 水痕
    stain = smoothstep(0.60, 0.74, blur(fbm(S, 7, 4, 7006), 2))
    drip = noise_streaks(S, 7007, 70, 3, 3.0) * 0.6
    stain = np.clip(stain * 0.9 + drip * smoothstep(0.3, 0.8, fbm(S, 5, 3, 7008)), 0, 1)

    h = 0.42 * bevel + 0.10 * (surf - 0.5) + 0.04 * (fine - 0.5)
    h -= 0.45 * grout
    h -= 0.35 * crack
    h -= 0.30 * chips
    h += 0.02 * (vnoise(S, 420, 7009) - 0.5)

    tile_col = np.array([0.560, 0.585, 0.560])
    shade = 0.88 + 0.16 * tt + 0.16 * (surf - 0.5) + 0.06 * (fine - 0.5)
    alb = tile_col[None, None, :] * shade[..., None]
    # 部分瓷砖偏青 / 偏黄
    teal = smoothstep(0.2, 0.9, tt)
    alb = lerp(alb, np.array([0.38, 0.50, 0.49])[None, None, :] * shade[..., None], (teal * 0.55)[..., None])
    grout_col = np.array([0.300, 0.285, 0.252])
    alb = lerp(alb, grout_col[None, None, :] * (0.8 + 0.4 * surf[..., None]), grout[..., None])
    # 黄褐色污渍 (加色混合, 不是乘法)
    alb = lerp(alb, np.array([0.435, 0.365, 0.200])[None, None, :], (stain * 0.50)[..., None])
    alb *= (1.0 - 0.12 * stain[..., None])
    alb *= (1.0 - 0.30 * crack[..., None])
    # 缺角露出砖坯
    alb = lerp(alb, np.array([0.545, 0.500, 0.435])[None, None, :], (chips * 0.85)[..., None])
    alb *= (1.0 - 0.22 * grout[..., None])
    alb += 0.02 * (fine[..., None] - 0.5)

    rough = 0.34 + 0.07 * (surf - 0.5) + 0.03 * (fine - 0.5)
    rough = lerp(rough, 0.90, grout)
    rough = lerp(rough, 0.78, chips)
    rough = lerp(rough, 0.50, stain * 0.6)
    rough = np.clip(rough, 0.26, 0.92)
    metal = np.zeros((S, S))
    ao = 1.0 - 0.45 * grout - 0.30 * crack - 0.30 * chips
    ao = np.clip(ao, 0.58, 1.0)

    save_rgb("tile_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("tile_normal.png", normal_from_height(h, 18.0))
    save_orm("tile_orm.png", ao, rough, metal)


# ================================================================ container
def build_container():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    dent = (fbm(S, 6, 3, 8001) - 0.5) * 9
    xs = xx + dent + (fbm(S, 3, 2, 8002) - 0.5) * 12
    t = (xs % 64.0) / 64.0
    rib = smoothstep(0.17, 0.235, t) * (1.0 - smoothstep(0.765, 0.83, t))
    rib = blur(rib, 1)

    paint = fbm(S, 5, 4, 8003)
    fade = smoothstep(0.30, 0.85, fbm(S, 8, 3, 8004))
    fine = fbm(S, 240, 2, 8005)
    sand = vnoise(S, 480, 8006)
    rust_n = fbm(S, 12, 4, 8007)
    valley = 1.0 - rib
    rust = smoothstep(0.60, 0.72, rust_n + 0.18 * valley) * (0.3 + 0.7 * fade)
    rust *= smoothstep(0.1, 0.55, fbm(S, 4, 3, 8008))
    rust = blur(rust, 1)
    chips = smoothstep(0.86, 0.93, fbm(S, 60, 3, 8009)) * (0.3 + 0.7 * valley)
    chips = np.maximum(chips, rust * 0.6)
    streaks = noise_streaks(S, 8010, 70, 3, 2.6) * (0.4 + 0.6 * rust)

    h = 0.72 * rib
    h += 0.10 * (paint - 0.5) + 0.05 * (fine - 0.5) + 0.05 * (sand - 0.5)
    h -= 0.18 * rust + 0.10 * chips
    h -= 0.06 * streaks

    base = np.array([0.118, 0.300, 0.278])
    shade = 0.80 + 0.30 * (paint - 0.5) + 0.16 * fade
    alb = base[None, None, :] * shade[..., None]
    alb = lerp(alb, np.array([0.30, 0.36, 0.33])[None, None, :] * shade[..., None], (fade * 0.55)[..., None])
    alb *= (1.0 - 0.20 * valley[..., None])
    alb *= (1.0 - 0.25 * streaks[..., None])
    rust_col = ramp(np.clip(0.32 * rust_n + 0.24 * paint + 0.30 * fine + 0.14 * sand, 0, 1),
                    [(0.0, (0.13, 0.060, 0.036)), (0.45, (0.33, 0.145, 0.062)),
                     (0.72, (0.46, 0.225, 0.092)), (0.88, (0.54, 0.30, 0.13)),
                     (1.0, (0.20, 0.10, 0.055))])
    rust_edge = np.clip(rust - blur(rust, 2), 0, 1) * 2.4
    rust_col *= (1.0 - 0.35 * np.clip(rust_edge, 0, 1)[..., None])
    alb = lerp(alb, rust_col, np.clip(rust + chips * 0.6, 0, 1)[..., None])
    alb *= (1.0 - 0.10 * smoothstep(0.4, 0.85, paint)[..., None])

    rough = 0.58 - 0.10 * (paint - 0.5) + 0.05 * (fine - 0.5)
    rough = lerp(rough, 0.88, rust)
    rough = lerp(rough, 0.30, streaks * 0.4)
    rough = np.clip(rough, 0.40, 0.85)
    metal = 0.45 + 0.10 * (paint - 0.5) - 0.30 * rust
    metal = np.clip(metal, 0.15, 0.62)
    ao = 1.0 - 0.30 * valley - 0.20 * rust - 0.10 * streaks
    ao = np.clip(ao, 0.6, 1.0)

    save_rgb("container_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("container_normal.png", normal_from_height(h, 26.0))
    save_orm("container_orm.png", ao, rough, metal)


# ================================================================ wood
def build_wood():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    bh = 128
    row = (yy // bh).astype(np.int64) % 8
    fy = yy % bh

    gapd = np.minimum(fy, bh - fy)
    gap = smoothstep(6.0, 1.2, gapd)
    gap = blur(gap, 1)

    warp = fbm(S, 3, 4, 9001)
    warp2 = fbm(S, 9, 2, 9013)
    grain_hi = aniso(S, 2, 100, 3, 9002)
    tint = rng(9004).normal(0.0, 1.0, (8, 1))
    bt = tint[row, 0]
    ringc = fy + (warp - 0.5) * 30 + bt * 11.0 + (warp2 - 0.5) * 7
    rings = 0.5 + 0.5 * np.sin(ringc * (2 * np.pi / 21.0))
    rings = rings ** 2.2
    rings = lerp(rings, grain_hi, 0.45)
    linevis = smoothstep(0.20, 0.80, aniso(S, 2, 9, 2, 9014))
    rings = rings * (0.45 + 0.55 * linevis)
    fine = fbm(S, 300, 2, 9005)
    knots = np.zeros((S, S))
    knotsN = np.zeros((S, S))
    kr = rng(9006)
    for i in range(3):
        kx, ky = kr.random() * S, kr.random() * S
        rr = kr.uniform(9, 16)
        d = radial_dist(S, kx, ky)
        ang = np.arctan2(yy - ky, xx - kx)
        ring = 0.5 + 0.5 * np.sin(d * 1.5 + 2.0 * fbm(S, 20, 2, 9007 + i))
        knotsN = np.maximum(knotsN, smoothstep(rr * 2.2, rr * 0.7, d))
        knots = np.maximum(knots, smoothstep(rr, rr * 0.35, d) * (0.55 + 0.45 * ring))
    knots = blur(knots, 1)
    knotsN = blur(knotsN, 2)

    # 钉子
    nails = np.zeros((S, S))
    for i in range(8):
        for nx in (70.0, 954.0):
            d = radial_dist(S, nx, i * bh + 64.0)
            nails = np.maximum(nails, smoothstep(5.0, 2.4, d))
    nail_ring = np.zeros((S, S))
    for i in range(8):
        for nx in (70.0, 954.0):
            d = radial_dist(S, nx, i * bh + 64.0)
            nail_ring = np.maximum(nail_ring, smoothstep(8.0, 5.0, d) - smoothstep(5.0, 3.0, d))

    stains = smoothstep(0.55, 0.75, blur(fbm(S, 6, 4, 9010), 2))
    wetedge = smoothstep(0.5, 0.9, fbm(S, 4, 3, 9011)) * 0.5

    h = 0.30 * (grain_hi - 0.5) + 0.18 * (rings - 0.5) + 0.10 * (fine - 0.5)
    h += 0.35 * knots * 0.6
    h -= 0.50 * gap
    h += 0.30 * nails
    h -= 0.10 * (vnoise(S, 430, 9012) - 0.5)

    base = np.array([0.290, 0.205, 0.132])
    shade = 0.90 + 0.22 * bt + 0.50 * (rings - 0.5) + 0.14 * (grain_hi - 0.5)
    alb = base[None, None, :] * shade[..., None]
    alb *= (1.0 - 0.38 * knotsN[..., None])
    alb *= (1.0 - 0.55 * gap[..., None])
    alb *= (1.0 - 0.26 * stains[..., None])
    alb *= (1.0 - 0.15 * wetedge[..., None])
    alb += 0.03 * (fine[..., None] - 0.5)
    # 钉子 (锈)
    alb = lerp(alb, np.array([0.085, 0.070, 0.058])[None, None, :], nails[..., None])
    alb = lerp(alb, np.array([0.045, 0.035, 0.028])[None, None, :], (nail_ring * 0.8)[..., None])
    # 钉子周围锈痕
    alb *= (1.0 - 0.15 * nail_ring[..., None])

    rough = 0.80 + 0.06 * (grain_hi - 0.5) - 0.05 * knotsN
    rough = lerp(rough, 0.90, gap)
    rough = lerp(rough, 0.55, nails)
    rough = np.clip(rough, 0.62, 0.94)
    metal = np.zeros((S, S))
    metal = lerp(metal, 0.55, nails)
    ao = 1.0 - 0.45 * gap - 0.30 * nails * 0.5 - 0.10 * knotsN
    ao = np.clip(ao, 0.6, 1.0)

    save_rgb("wood_albedo.png", alb, min_val=8.0 / 255.0)
    save_rgb("wood_normal.png", normal_from_height(h, 16.0))
    save_orm("wood_orm.png", ao, rough, metal)


# ================================================================ fx / decals
def build_glow():
    S = 256
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    r = np.sqrt((xx - S / 2) ** 2 + (yy - S / 2) ** 2) / (S / 2)
    a = np.exp(-(r * 2.30) ** 2) * 0.65 + np.exp(-(r * 5.0) ** 2) * 0.35
    a *= smoothstep(1.0, 0.93, r)
    rgb = np.ones((S, S, 3))
    rgb *= np.array([1.0, 0.985, 0.96])
    save_rgba("glow.png", rgb, np.clip(a, 0, 1))


def build_rain():
    W, H = 32, 256
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    cx = W / 2 + (rect_fbm(W, H, 4, 2, 11001) - 0.5) * 4.0
    a = np.exp(-((xx - cx) / 1.45) ** 2)
    fade = smoothstep(0.0, 0.10, yy / H) * smoothstep(1.0, 0.70, yy / H)
    a *= fade
    a *= 0.80 + 0.20 * (np.sin(yy * 0.30) * 0.5 + 0.5)
    rgb = np.ones((H, W, 3))
    save_rgba("rain_streak.png", rgb, np.clip(a, 0, 1))


def build_spark():
    S = 64
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    dx = (xx - S / 2) / (S / 2)
    dy = (yy - S / 2) / (S / 2)
    r = np.sqrt(dx * dx + dy * dy)
    core = np.exp(-(r * 4.6) ** 2)
    halo = np.exp(-(r * 2.0) ** 2) * 0.35
    flare = (np.exp(-np.abs(dy) * 26) * np.exp(-np.abs(dx) * 1.6) * 0.4
             + np.exp(-np.abs(dx) * 26) * np.exp(-np.abs(dy) * 1.6) * 0.25)
    a = np.clip(core + halo + flare, 0, 1) * smoothstep(1.0, 0.88, r)
    rgb = np.stack([np.ones_like(a), np.ones_like(a) * 0.93, np.ones_like(a) * 0.80], -1)
    save_rgba("spark.png", rgb, a)


def build_smoke():
    S = 256
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    r = np.sqrt((xx - S / 2) ** 2 + (yy - S / 2) ** 2) / (S / 2)
    n = fbm(S, 4, 5, 12001)
    n2 = fbm(S, 7, 3, 12002)
    n = sample_wrap(n, xx + (n2 - 0.5) * 60, yy + (n2 - 0.5) * 60)
    n = norm01(n)
    puff = blur(n, 3)
    fall = smoothstep(1.0, 0.05, r)
    a = fall * (0.30 + 0.70 * smoothstep(0.20, 0.80, puff))
    a = blur(a, 3) * fall
    a = np.clip(a * 1.25, 0, 1)
    rgb = np.ones((S, S, 3)) * (0.86 + 0.14 * n[..., None])
    save_rgba("smoke.png", rgb, a)


def build_hole():
    S = 128
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    cx = cy = S / 2.0
    r = radial_dist(S, cx, cy)
    ang = np.arctan2(yy - cy, xx - cx)
    wob = 1.0 + 0.10 * np.sin(ang * 7.0) + 0.06 * np.sin(ang * 13.0 + 1.3)
    hole = smoothstep(14.0 * wob, 10.0 * wob, r)
    ring = smoothstep(26.0 * wob, 13.0, r) - hole
    scorch = smoothstep(36.0 * wob, 22.0, r) - smoothstep(25.0 * wob, 18.0, r)
    # 崩裂亮边
    bright = ring * (0.72 + 0.28 * fbm(S, 30, 3, 13001))
    # 放射裂纹
    sr = rng(13002)
    segs = []
    for i in range(7):
        a0 = sr.uniform(0, 6.283)
        pts = [(cx, cy)]
        rr = 14.0
        for k in range(3):
            a0 += sr.normal(0, 0.22)
            rr += sr.uniform(6, 12)
            pts.append((cx + math.cos(a0) * rr, cy + math.sin(a0) * rr))
        segs.append(pts)
    crack = line_mask_wrap(S, S, segs, 1, blur_px=0.6)
    crack *= smoothstep(0.25, 0.6, fbm(S, 20, 2, 13003))

    rgb = np.zeros((S, S, 3))
    rgb[..., 0] = 0.040 * hole + 0.66 * bright + 0.10 * crack + 0.055 * scorch
    rgb[..., 1] = 0.038 * hole + 0.63 * bright + 0.09 * crack + 0.050 * scorch
    rgb[..., 2] = 0.040 * hole + 0.58 * bright + 0.08 * crack + 0.048 * scorch
    alpha = np.clip(hole + bright * 0.95 + crack * 0.8 + scorch * 0.9, 0, 1)
    alpha = blur(alpha, 1)
    save_rgba("decal_hole.png", rgb, alpha)


def build_static():
    S = 512
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    n = vnoise(S, 512, 14001) * 0.7 + vnoise(S, 256, 14002) * 0.3
    n = norm01(n)
    scan = 0.72 + 0.28 * np.sin(yy * 2.0 * np.pi / 3.0)
    band = 1.0 + 0.35 * np.exp(-((yy - S * 0.35) / 40.0) ** 2)
    v = n * scan * band
    v = v ** 0.85
    # 偶尔的横向亮条
    for y0 in (74, 231, 402):
        v += 0.22 * np.exp(-((yy - y0) / 2.6) ** 2)
    for y0 in (150, 330, 470):
        v -= 0.18 * np.exp(-((yy - y0) / 3.2) ** 2)
    v = np.clip(norm01(v, 0.12, 1.0) * 0.88 + 0.03, 0, 1)
    save_gray("screen_static.png", v)


def build_noise_tex():
    S = 512
    n = fbm(S, 4, 6, 15001)
    n = 0.6 * n + 0.4 * fbm(S, 16, 4, 15002)
    n = norm01(n, 0.0, 1.0)
    n = 0.5 + (n - 0.5) * 1.25
    save_gray("noise.png", np.clip(n, 0, 1))


def build_caution():
    W, H = 512, 128
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    wob = (rect_fbm(W, H, 12, 2, 16001) - 0.5) * 6.0
    s = ((xx + yy + wob) % 64.0) / 64.0
    stripe = smoothstep(0.46, 0.50, s) * (1.0 - smoothstep(0.96, 1.0, s))
    # 掉漆: 露出底层深色
    wear = smoothstep(0.58, 0.70, rect_fbm(W, H, 10, 4, 16002))
    wear = np.maximum(wear, smoothstep(0.40, 0.62, blur(rect_fbm(W, H, 3, 3, 16003), 2)))
    sr = rng(16005)
    segs = []
    for _ in range(34):
        x0, y0 = sr.random() * W, sr.random() * H
        ang = sr.normal(0, 0.20)
        ln = sr.uniform(12, 80)
        segs.append([(x0, y0), (x0 + ln * math.cos(ang), y0 + ln * math.sin(ang))])
    scratches = line_mask_wrap(W, H, segs, 1)
    dirt = smoothstep(0.45, 0.82, rect_fbm(W, H, 6, 3, 16004)) * 0.55

    yellow = np.array([0.640, 0.500, 0.080])
    dark = np.array([0.052, 0.055, 0.060])
    alb = np.empty((H, W, 3))
    alb[:] = dark
    alb = lerp(alb, np.broadcast_to(yellow, (H, W, 3)), stripe[..., None])
    alb = lerp(alb, np.broadcast_to(dark * 1.5, (H, W, 3)), (wear * 0.80)[..., None])
    alb *= (1.0 - 0.50 * scratches[..., None])
    alb *= (1.0 - 0.30 * dirt[..., None])
    alb += (rect_fbm(W, H, 220, 2, 16006)[..., None] - 0.5) * 0.03

    save_rgb("caution_stripes.png", alb, min_val=8.0 / 255.0)


# ================================================================ facades
def _text_mask(w, h, text, size, xy, anchor="mm", bold=True, stroke=0):
    img = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT_BOLD if bold else FONT_REG, int(size))
    d.text(xy, text, font=f, fill=255, anchor=anchor,
           stroke_width=int(stroke), stroke_fill=255)
    return np.array(img, dtype=np.float64) / 255.0


def _facade_wall(S, seed, base_col, warmth=0.0):
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    wall = fbm(S, 7, 5, seed)
    fine = fbm(S, 240, 2, seed + 1)
    grime = smoothstep(0.45, 0.78, blur(fbm(S, 6, 4, seed + 2), 2))
    streak = noise_streaks(S, seed + 3, 90, 3, 2.8)
    streak *= smoothstep(0.2, 0.8, fbm(S, 5, 3, seed + 4))
    vg = np.clip(yy / S, 0, 1)
    soot = smoothstep(0.35, 1.0, vg) * 0.55 + 0.45 * smoothstep(0.0, 0.25, vg)
    shade = 0.80 + 0.34 * (wall - 0.5) * 2.0 + 0.10 * (fine - 0.5)
    alb = np.array(base_col)[None, None, :] * shade[..., None]
    alb[..., 0] *= (1.0 + 0.06 * warmth)
    alb *= (1.0 - 0.30 * grime[..., None])
    alb *= (1.0 - 0.22 * streak[..., None])
    alb *= (0.80 + 0.20 * np.clip(1 - soot, 0, 1))[..., None]
    h = 0.40 * (wall - 0.5) + 0.10 * (fine - 0.5) - 0.10 * grime
    rough = 0.86 + 0.05 * (fine - 0.5) + 0.06 * grime
    ao = np.clip(0.95 - 0.15 * grime - 0.08 * streak, 0.65, 1.0)
    metal = np.zeros((S, S))
    return alb, h, rough, ao, metal, grime, streak


def build_facade_office():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    alb, h, rough, ao, metal, grime, streak = _facade_wall(
        S, 20001, (0.180, 0.186, 0.190), warmth=0.0)
    emis = np.zeros((S, S, 3))

    frame_col = np.array([0.105, 0.115, 0.128])
    sill_col = np.array([0.215, 0.215, 0.205])
    glass_col = np.array([0.020, 0.030, 0.042])
    cell = 256
    wr = rng(20100)
    lit_panes = []
    broken = [(0, 1, 0), (2, 2, 3)]

    for gy in range(4):
        for gx in range(4):
            X0 = gx * cell + 28
            X1 = X0 + 200
            Y0 = gy * cell + 52
            Y1 = Y0 + 172
            # 楼板带 (窗下方) 更亮一点 + 阴影线
            alb[Y1 + 8:Y1 + 30, gx * cell + 4:gx * cell + cell - 4] *= 1.08
            alb[Y1 + 30:Y1 + 34, gx * cell + 4:gx * cell + cell - 4] *= 0.62
            h[Y1 + 8:Y1 + 30, gx * cell + 4:gx * cell + cell - 4] += 0.02
            # 窗上阴影
            alb[Y0 - 20:Y0 - 8, X0 - 10:X1 + 10] *= 0.72
            # 窗台
            alb[Y1 + 4:Y1 + 12, X0 - 12:X1 + 12] = sill_col * (0.85 + 0.2 * grime[Y1 + 4:Y1 + 12, X0 - 12:X1 + 12][..., None])
            h[Y1 + 4:Y1 + 12, X0 - 12:X1 + 12] += 0.05
            rough[Y1 + 4:Y1 + 12, X0 - 12:X1 + 12] = 0.82
            # 窗框
            alb[Y0 - 8:Y1 + 4, X0 - 8:X1 + 8] = frame_col
            h[Y0 - 8:Y1 + 4, X0 - 8:X1 + 8] -= 0.03
            rough[Y0 - 8:Y1 + 4, X0 - 8:X1 + 8] = 0.42
            metal[Y0 - 8:Y1 + 4, X0 - 8:X1 + 8] = 0.55
            # 玻璃底色 + 反光
            gv = np.linspace(0, 1, Y1 - Y0)[:, None, None]
            refl = 0.35 + 0.9 * (1 - gv) ** 2
            alb[Y0:Y1, X0:X1] = glass_col[None, None, :] * (0.6 + 0.8 * refl)
            h[Y0:Y1, X0:X1] -= 0.02
            rough[Y0:Y1, X0:X1] = 0.10
            metal[Y0:Y1, X0:X1] = 0.15
            # 斜向反光带
            gy_, gx_ = np.mgrid[Y0:Y1, X0:X1]
            band = smoothstep(30, 0, np.abs((gx_ - X0) - (gy_ - Y0) * 0.7 - 40))
            alb[Y0:Y1, X0:X1] += (band * 0.045)[..., None]
            # 天空反光: 上部更亮
            wyv = np.linspace(0, 1, Y1 - Y0)[:, None, None]
            alb[Y0:Y1, X0:X1] += (0.028 * (1 - wyv) ** 1.6) * np.array([0.72, 0.84, 1.0])[None, None, :]
            # 玻璃内噪点/反光斑
            gl_n = fbm(S, 40, 3, 20150)[Y0:Y1, X0:X1]
            alb[Y0:Y1, X0:X1] *= (0.82 + 0.36 * gl_n)[..., None]
            # 中挺
            xm = (X0 + X1) // 2
            ym = Y0 + 72
            for (a0, a1, b0, b1) in [(xm - 2, xm + 3, Y0, Y1), (X0, X1, ym - 2, ym + 3)]:
                alb[a0:a1, b0:b1] = frame_col
                h[a0:a1, b0:b1] -= 0.01
                rough[a0:a1, b0:b1] = 0.40
                metal[a0:a1, b0:b1] = 0.6
            panes = [(X0, xm - 4, Y0, ym - 4), (xm + 5, X1, Y0, ym - 4),
                     (X0, xm - 4, ym + 5, Y1), (xm + 5, X1, ym + 5, Y1)]
            for pi, (px0, px1, py0, py1) in enumerate(panes):
                is_broken = (gx, gy, pi) in broken
                if is_broken:
                    alb[py0:py1, px0:px1] *= 0.55
                    # 裂纹
                    PH, PW = py1 - py0, px1 - px0
                    crack = np.zeros((PH, PW))
                    cr = rng(20200 + gx * 17 + gy * 31 + pi)
                    for _ in range(4):
                        cx0, cy0 = cr.random() * PW, cr.random() * PH
                        ang = cr.uniform(0, 6.28)
                        for _k in range(3):
                            ang += cr.normal(0, 0.4)
                            cx1 = cx0 + math.cos(ang) * cr.uniform(8, 22)
                            cy1 = cy0 + math.sin(ang) * cr.uniform(8, 22)
                            n = 22
                            for t in range(n):
                                sx = int(px0 + cx0 + (cx1 - cx0) * t / n)
                                sy = int(py0 + cy0 + (cy1 - cy0) * t / n)
                                if 0 <= sx < S and 0 <= sy < S:
                                    crack[min(max(sy - py0, 0), PH - 1),
                                          min(max(sx - px0, 0), PW - 1)] = 1
                            cx0, cy0 = cx1, cy1
                    crack = blur(crack, 0)
                    alb[py0:py1, px0:px1] *= (1.0 - 0.7 * crack[..., None])
                    continue

                lit = wr.random() < 0.52
                # 百叶窗
                bl = wr.random() < 0.38
                bfrac = wr.uniform(0.30, 0.78) if bl else 0.0
                PH, PW = py1 - py0, px1 - px0
                if bl and bfrac > 0:
                    nrows = int(PH * bfrac)
                    slat = ((np.arange(nrows)[:, None] // 2) % 2 == 0).astype(np.float64)
                    slat = blur(slat, 1)
                    alb[py0:py0 + nrows, px0:px1] = alb[py0:py0 + nrows, px0:px1] * 0.62 \
                        + np.array([0.150, 0.155, 0.145])[None, None, :] * slat[..., None]
                    h[py0:py0 + nrows, px0:px1] += 0.01 * slat
                if lit:
                    warm = wr.random() > 0.45
                    col = np.array([1.0, 0.74, 0.44]) if warm else np.array([0.48, 0.86, 1.0])
                    col = col * wr.uniform(0.55, 1.0)
                    val = np.ones((PH, PW, 3)) * col[None, None, :]
                    if bl and bfrac > 0:
                        nrows = int(PH * bfrac)
                        slat2 = 0.25 + 0.75 * (((np.arange(nrows)[:, None] // 2) % 2 == 0).astype(np.float64))
                        val[:nrows] *= slat2[..., None]
                    val = np.clip(val * (1.05 + 0.35 * wr.random()), 0, 1)
                    emis[py0:py1, px0:px1] = val
                    alb[py0:py1, px0:px1] = alb[py0:py1, px0:px1] * 0.72 + col[None, None, :] * 0.10
                    lit_panes.append((px0, px1, py0, py1, col))

    # 顶部檐口阴影
    alb[:18, :] *= 0.55
    h[:18, :] -= 0.05
    ao[:18, :] = 0.62

    save_rgb("facade_office_albedo.png", alb, min_val=8.0 / 255.0)
    e8 = np.clip(emis, 0, 1)
    u8 = (e8 * 255 + 0.5).astype(np.uint8)
    Image.fromarray(u8, "RGB").save(os.path.join(OUT, "facade_office_emissive.png"), optimize=True)
    _record("facade_office_emissive.png", e8, u8)


def build_facade_apartment():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    alb, h, rough, ao, metal, grime, streak = _facade_wall(
        S, 21001, (0.225, 0.198, 0.170), warmth=0.04)
    emis = np.zeros((S, S, 3))
    # 剥落墙皮
    peel = smoothstep(0.66, 0.74, fbm(S, 12, 4, 21010))
    alb = lerp(alb, np.array([0.255, 0.240, 0.215])[None, None, :], (peel * 0.40)[..., None])
    h -= 0.12 * peel

    frame_col = np.array([0.285, 0.275, 0.250])
    wr = rng(21100)
    cols, rows = 6, 5
    cw, chh = S / cols, S / rows
    for r in range(rows):
        for c in range(cols):
            X0 = int(c * cw + cw / 2 - 43)
            X1 = X0 + 86
            Y0 = int(r * chh + 26)
            Y1 = Y0 + 112
            m = (Y0 + Y1) // 2
            # 窗框 (水泥/木)
            alb[Y0 - 6:Y1 + 6, X0 - 6:X1 + 6] = frame_col * (0.75 + 0.3 * grime[Y0 - 6:Y1 + 6, X0 - 6:X1 + 6][..., None])
            h[Y0 - 6:Y1 + 6, X0 - 6:X1 + 6] += 0.02
            rough[Y0 - 6:Y1 + 6, X0 - 6:X1 + 6] = 0.78
            # 玻璃
            alb[Y0:Y1, X0:X1] = np.array([0.020, 0.026, 0.032])
            rough[Y0:Y1, X0:X1] = 0.14
            metal[Y0:Y1, X0:X1] = 0.1
            # 窗棂十字
            alb[m - 2:m + 2, X0:X1] = frame_col * 0.8
            alb[Y0:Y1, (X0 + X1) // 2 - 2:(X0 + X1) // 2 + 2] = frame_col * 0.8
            # 窗帘 / 灯光
            lit = wr.random() < 0.55
            if lit:
                warm = wr.random() > 0.3
                col = (np.array([1.0, 0.70, 0.40]) if warm else np.array([0.55, 0.85, 1.0]))
                col = col * wr.uniform(0.30, 0.9)
                curtain = smoothstep(0.45, 0.55,
                                     (np.linspace(0, 1, Y1 - Y0)[:, None] * 0.8
                                      + wr.uniform(0, 0.4)))
                val = np.ones((Y1 - Y0, X1 - X0, 3)) * col[None, None, :] * (0.55 + 0.45 * curtain[..., None])
                emis[Y0:Y1, X0:X1] = val
                alb[Y0:Y1, X0:X1] = alb[Y0:Y1, X0:X1] * 0.7 + col[None, None, :] * 0.10
                if wr.random() < 0.5:  # 半拉窗帘
                    cy0 = Y0 + int((Y1 - Y0) * wr.uniform(0.1, 0.4))
                    emis[cy0:Y1, X0:X1] *= 0.35
                    alb[cy0:Y1, X0:X1] = alb[cy0:Y1, X0:X1] * 0.5 + np.array([0.20, 0.18, 0.16])[None, None, :]
            # 防盗网
            if wr.random() < 0.45:
                gx0, gx1, gy0, gy1 = X0 - 10, X1 + 10, Y0 - 8, Y1 + 8
                bars = np.zeros((gy1 - gy0, gx1 - gx0))
                bars[:, ::11] = 1
                bars[::38, :] = 1
                alb[gy0:gy1, gx0:gx1] = lerp(alb[gy0:gy1, gx0:gx1],
                                             np.array([0.10, 0.10, 0.10])[None, None, :],
                                             (bars * 0.9)[..., None])
            # 空调外机
            if wr.random() < 0.38:
                ax0 = X1 - 30
                ax1 = ax0 + 64
                ay0 = Y1 + 14
                ay1 = ay0 + 42
                if ax1 < S and ay1 < S:
                    alb[ay0:ay1, ax0:ax1] = np.array([0.20, 0.20, 0.19])
                    alb[ay0:ay0 + 3, ax0:ax1] = np.array([0.34, 0.34, 0.33])
                    alb[ay1 - 3:ay1, ax0:ax1] *= 0.6
                    grille = ((np.arange(ax0 + 4, ax1 - 4)[None, :] // 3) % 2 == 0).astype(np.float64)
                    alb[ay0 + 4:ay1 - 4, ax0 + 4:ax1 - 4] *= (0.75 + 0.25 * grille[..., None])
                    h[ay0:ay1, ax0:ax1] += 0.10
                    rough[ay0:ay1, ax0:ax1] = 0.72
                    metal[ay0:ay1, ax0:ax1] = 0.35
                    # 锈水痕
                    for sx in range(ax0, ax1, 5):
                        if wr.random() < 0.4:
                            alb[ay1:min(ay1 + 60, S), sx:sx + 2] *= 0.86

    # 立管
    for px in (int(S * 0.28), int(S * 0.74)):
        alb[:, px - 7:px + 7] = np.array([0.20, 0.195, 0.185])
        alb[:, px - 7:px - 5] *= 1.25
        alb[:, px + 5:px + 7] *= 0.7
        h[:, px - 7:px + 7] += 0.06
        rough[:, px - 7:px + 7] = 0.55
        metal[:, px - 7:px + 7] = 0.45
        for by in range(80, S, 220):
            alb[by:by + 8, px - 11:px + 11] = np.array([0.12, 0.12, 0.115])
            h[by:by + 8, px - 11:px + 11] += 0.05

    save_rgb("facade_apartment_albedo.png", alb, min_val=8.0 / 255.0)
    e8 = np.clip(emis, 0, 1)
    u8 = (e8 * 255 + 0.5).astype(np.uint8)
    Image.fromarray(u8, "RGB").save(os.path.join(OUT, "facade_apartment_emissive.png"), optimize=True)
    _record("facade_apartment_emissive.png", e8, u8)


def build_facade_shop():
    S = 1024
    yy, xx = np.mgrid[0:S, 0:S].astype(np.float64)
    alb, h, rough, ao, metal, grime, streak = _facade_wall(
        S, 22001, (0.170, 0.172, 0.175), warmth=0.02)
    emis = np.zeros((S, S, 3))

    # --- 上层小窗 (2 行 x 6 列)
    wr = rng(22100)
    for r in range(2):
        for c in range(6):
            cx0 = int(c * 170.7 + 44)
            cy0 = 36 + r * 128
            cwid, chei = 82, 92
            X1, Y1 = cx0 + cwid, cy0 + chei
            alb[cy0 - 7:Y1 + 7, cx0 - 7:X1 + 7] = np.array([0.135, 0.140, 0.145])
            alb[cy0 - 7:Y1 + 7, cx0 - 7:X1 + 7] *= (0.85 + 0.3 * grime[cy0 - 7:Y1 + 7, cx0 - 7:X1 + 7][..., None])
            alb[Y1 + 7:Y1 + 13, cx0 - 9:X1 + 9] = np.array([0.26, 0.26, 0.25])
            alb[cy0:Y1, cx0:X1] = np.array([0.026, 0.032, 0.038])
            wgv = np.linspace(0, 1, chei)[:, None, None]
            alb[cy0:Y1, cx0:X1] += (0.010 + 0.026 * (1 - wgv) ** 2)
            rough[cy0:Y1, cx0:X1] = 0.16
            metal[cy0:Y1, cx0:X1] = 0.2
            if wr.random() < 0.4:
                col = np.array([1.0, 0.78, 0.5]) * wr.uniform(0.3, 0.8)
                emis[cy0:Y1, cx0:X1] = col[None, None, :]
                alb[cy0:Y1, cx0:X1] += col[None, None, :] * 0.18

    # --- 灯箱招牌带 (y 330..464)
    sy0, sy1 = 330, 464
    alb[sy0:sy1, 0:S] = np.array([0.075, 0.078, 0.085])
    h[sy0:sy1, 0:S] += 0.06
    rough[sy0:sy1, 0:S] = 0.45
    metal[sy0:sy1, 0:S] = 0.3
    # 招牌底板边缘
    alb[sy0 - 8:sy0, 0:S] = np.array([0.13, 0.135, 0.14])
    alb[sy1:sy1 + 6, 0:S] = np.array([0.10, 0.10, 0.105])
    sign_col = np.array([1.0, 0.22, 0.62])
    txt = _text_mask(S, S, "拉面 · RAMEN", 88, (S / 2, sy0 + 48), "mm", True)
    txt2 = _text_mask(S, S, "第九区 · SECTOR 09 · 24H", 38, (S / 2, sy0 + 106), "mm", False)
    glow = txt * 1.0 + txt2 * 0.65
    emis[sy0:sy1] += glow[sy0:sy1, :, None] * sign_col[None, None, :] * 1.0
    alb[sy0:sy1] = alb[sy0:sy1] * (1 - 0.55 * glow[sy0:sy1, :, None]) \
        + sign_col[None, None, :] * (glow[sy0:sy1, :, None] * 0.55)

    # --- 地面层 (y 470..1024): 两间卷帘门 + 中间玻璃门
    g0 = 470
    alb[g0:g0 + 10, :] *= 0.7
    for bx0, bx1 in ((26, 452), (572, 998)):
        alb[g0:g0 + 20, bx0 - 12:bx1 + 12] = np.array([0.10, 0.11, 0.12])
        # 卷帘
        shut = alb[g0 + 20:1004, bx0:bx1] * 0.0 + np.array([0.155, 0.17, 0.18])[None, None, :]
        rib = np.sin((np.arange(g0 + 20, 1004) - g0) * np.pi / 6.0)[:, None]
        shut = shut * (0.78 + 0.35 * (0.5 + 0.5 * rib))[..., None]
        alb[g0 + 20:1004, bx0:bx1] = shut
        grime_l = smoothstep(0.5, 1.0, (np.arange(g0 + 20, 1004)[:, None] - g0) / 534.0)
        alb[g0 + 20:1004, bx0:bx1] *= (1.0 - 0.30 * grime_l)[..., None]
        h[g0 + 20:1004, bx0:bx1] += 0.10 * (0.5 + 0.5 * rib)
        rough[g0 + 20:1004, bx0:bx1] = 0.52
        metal[g0 + 20:1004, bx0:bx1] = 0.55
        # 卷帘导轨
        alb[g0 + 16:1004, bx0 - 8:bx0] = np.array([0.09, 0.095, 0.10])
        alb[g0 + 16:1004, bx1:bx1 + 8] = np.array([0.09, 0.095, 0.10])

    # 玻璃门 (中间)
    dx0, dx1 = 458, 566
    alb[g0 + 16:1004, dx0 - 10:dx0] = np.array([0.13, 0.135, 0.14])
    alb[g0 + 16:1004, dx1:dx1 + 10] = np.array([0.13, 0.135, 0.14])
    alb[g0 + 16:1004, dx0:dx1] = np.array([0.030, 0.045, 0.052])
    rough[g0 + 16:1004, dx0:dx1] = 0.08
    metal[g0 + 16:1004, dx0:dx1] = 0.2
    # 玻璃门反光
    dgy, dgx = np.mgrid[g0 + 16:1004, dx0:dx1]
    refl = smoothstep(26, 0, np.abs((dgx - dx0) - (dgy - g0) * 0.5 - 20))
    alb[g0 + 16:1004, dx0:dx1] += (refl * 0.05)[..., None]
    # 门内暖光 (下半部)
    dg = smoothstep(g0 + 300, g0 + 520, np.arange(g0 + 16, 1004)[:, None] * np.ones((1, dx1 - dx0)))
    door_col = np.array([1.0, 0.72, 0.42])
    emis[g0 + 16:1004, dx0:dx1] = door_col[None, None, :] * (0.35 + 0.45 * dg[..., None])
    alb[g0 + 16:1004, dx0:dx1] += door_col[None, None, :] * (0.15 + 0.2 * dg[..., None])
    # 门框横档
    for my in (g0 + 250, g0 + 640):
        alb[my:my + 8, dx0:dx1] = np.array([0.14, 0.145, 0.15])
        emis[my:my + 8, dx0:dx1] *= 0.2
    # 门中梃
    alb[g0 + 16:1004, dx0 + 52:dx0 + 58] = np.array([0.13, 0.135, 0.14])
    emis[g0 + 16:1004, dx0 + 52:dx0 + 58] *= 0.25
    # 卷帘门顶部卷轴箱
    for bx0, bx1 in ((26, 452), (572, 998)):
        alb[g0 - 6:g0 + 22, bx0 - 16:bx1 + 16] = np.array([0.115, 0.12, 0.13])
        h[g0 - 6:g0 + 22, bx0 - 16:bx1 + 16] += 0.10

    # 地面污渍
    grime_low = smoothstep(0.75, 1.0, yy / S)
    alb *= (1.0 - 0.25 * grime_low)[..., None]

    save_rgb("facade_shop_albedo.png", alb, min_val=8.0 / 255.0)
    e8 = np.clip(emis, 0, 1)
    u8 = (e8 * 255 + 0.5).astype(np.uint8)
    Image.fromarray(u8, "RGB").save(os.path.join(OUT, "facade_shop_emissive.png"), optimize=True)
    _record("facade_shop_emissive.png", e8, u8)


# ================================================================ posters
def _add_noise_layer(arr, seed, amount=0.05, freq=3):
    H, W = arr.shape[:2]
    n = rect_fbm(W, H, freq, 5, seed)
    return arr * (1.0 + (n - 0.5) * amount * 2.0)[..., None]


def _halftone(arr, period=5, amount=0.10):
    H, W = arr.shape[:2]
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float64)
    d = 0.5 + 0.5 * np.cos(xx * 2 * np.pi / period) * np.cos(yy * 2 * np.pi / period)
    return arr * (1.0 - amount * d[..., None])


def _scanlines(arr, period=4, amount=0.12):
    H = arr.shape[0]
    yy = np.arange(H)[:, None]
    s = 1.0 - amount * (0.5 + 0.5 * np.cos(yy * 2 * np.pi / period))
    return arr * s[..., None]


def _grunge_poster(arr, seed, strength=0.35):
    H, W = arr.shape[:2]
    s = 1.0 - strength * smoothstep(0.55, 0.85, fbm(max(H, W), 5, 5, seed)[:H, :W])
    arr = arr * s[..., None]
    # 划痕
    sr = rng(seed + 1)
    segs = []
    for _ in range(18):
        x0, y0 = sr.random() * W, sr.random() * H
        ang = sr.normal(0, 0.5)
        ln = sr.uniform(20, 160)
        segs.append([(x0, y0), (x0 + ln * math.cos(ang), y0 + ln * math.sin(ang))])
    scr = line_mask_wrap(W, H, segs, 1)
    arr = arr * (1.0 - 0.25 * scr[..., None])
    return arr


def _poster_base(W, H, seed, c_top, c_bot):
    yy = np.linspace(0, 1, H)[:, None, None]
    arr = np.array(c_top)[None, None, :] * (1 - yy) + np.array(c_bot)[None, None, :] * yy
    arr = np.repeat(arr, W, axis=1)
    n = fbm(max(W, H), 6, 5, seed)[:H, :W]
    arr = arr * (0.82 + 0.36 * n[..., None])
    return arr


def build_poster1():
    W, H = 512, 1024
    arr = _poster_base(W, H, 23001, (0.055, 0.02, 0.06), (0.02, 0.015, 0.03))
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    magenta = (255, 40, 150)
    cyan = (40, 240, 255)
    # 几何: 大圆 + 斜条
    d.ellipse([86, 150, 426, 490], outline=magenta, width=10)
    d.ellipse([150, 214, 362, 426], outline=cyan, width=4)
    for i in range(9):
        y = 120 + i * 16
        d.line([(30, y), (140, y - 70)], fill=(120, 20, 70), width=6)
    d.polygon([(330, 560), (470, 700), (330, 700)], fill=(30, 80, 95))
    d.rectangle([40, 520, 100, 900], fill=(150, 25, 95))
    f1 = ImageFont.truetype(FONT_BOLD, 128)
    f2 = ImageFont.truetype(FONT_REG, 30)
    f3 = ImageFont.truetype(FONT_BOLD, 40)
    d.text((256, 600), "义体", font=f1, fill=(255, 245, 250), anchor="mm")
    d.text((256, 720), "改造", font=f1, fill=(255, 60, 170), anchor="mm")
    d.text((256, 800), "CHROME BODY CLINIC", font=f2, fill=(120, 230, 240), anchor="mm")
    d.text((256, 845), "第九街区 · 免费试用", font=f3, fill=(230, 230, 240), anchor="mm")
    d.text((256, 950), "SECTOR 09 / 24H", font=f2, fill=(255, 60, 170), anchor="mm")
    # 竖排小字
    d.text((470, 300), "神经", font=f2, fill=(255, 90, 170), anchor="mm")
    d.text((470, 340), "接口", font=f2, fill=(255, 90, 170), anchor="mm")

    arr = np.array(img, dtype=np.float64) / 255.0
    arr = _scanlines(arr, 4, 0.13)
    arr = _halftone(arr, 5, 0.14)
    arr = _add_noise_layer(arr, 23002, 0.06, 40)
    arr = _grunge_poster(arr, 23003, 0.30)
    # 印刷偏色
    arr[..., 0] *= 1.04
    arr[..., 1] *= 0.98
    save_rgb("poster_1.png", arr, min_val=4.0 / 255.0)


def build_poster2():
    W, H = 512, 1024
    arr = _poster_base(W, H, 24001, (0.02, 0.05, 0.075), (0.055, 0.02, 0.02))
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    cyan = (40, 235, 245)
    red = (255, 70, 55)
    # 大碗轮廓
    d.arc([70, 240, 442, 612], start=0, end=180, fill=cyan, width=12)
    d.line([(70, 426), (442, 426)], fill=cyan, width=6)
    for i in range(7):
        x = 110 + i * 48
        d.arc([x - 18, 150 - i * 4, x + 18, 210], start=200, end=340, fill=(230, 220, 210), width=4)
    d.rectangle([0, 780, 512, 900], fill=(120, 12, 12))
    f1 = ImageFont.truetype(FONT_BOLD, 120)
    f2 = ImageFont.truetype(FONT_REG, 28)
    f3 = ImageFont.truetype(FONT_BOLD, 46)
    d.text((256, 520), "无限", font=f1, fill=(255, 240, 230), anchor="mm")
    d.text((256, 640), "拉面", font=f1, fill=(255, 80, 60), anchor="mm")
    d.text((256, 740), "ENDLESS NOODLE", font=f2, fill=(120, 235, 245), anchor="mm")
    d.text((256, 840), "第九区 · 深夜营业", font=f3, fill=(255, 230, 210), anchor="mm")
    d.text((256, 890), "一碗管饱 · 加面免费", font=f2, fill=(255, 190, 160), anchor="mm")
    d.text((70, 960), "09", font=ImageFont.truetype(FONT_BOLD, 70), fill=(255, 80, 60), anchor="lm")
    d.text((440, 960), "RAMEN", font=f2, fill=(120, 235, 245), anchor="rm")

    arr = np.array(img, dtype=np.float64) / 255.0
    arr = _scanlines(arr, 3, 0.10)
    arr = _halftone(arr, 4, 0.12)
    arr = _add_noise_layer(arr, 24002, 0.05, 50)
    arr = _grunge_poster(arr, 24003, 0.32)
    arr[..., 2] *= 1.03
    save_rgb("poster_2.png", arr, min_val=4.0 / 255.0)


def build_poster3():
    W, H = 512, 1024
    arr = _poster_base(W, H, 25001, (0.03, 0.02, 0.05), (0.005, 0.02, 0.03))
    img = Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    magenta = (255, 30, 130)
    cyan = (30, 245, 235)
    # 瓶子剪影
    d.rounded_rectangle([196, 210, 316, 560], radius=26, outline=cyan, width=6)
    d.rectangle([232, 150, 280, 215], fill=(40, 90, 100))
    d.ellipse([200, 480, 312, 556], fill=(70, 20, 55))
    for i in range(5):
        d.line([(210 + i * 24, 250), (210 + i * 24, 470)], fill=(30, 90, 95), width=2)
    d.line([(60, 620), (452, 620)], fill=magenta, width=8)
    f1 = ImageFont.truetype(FONT_BOLD, 116)
    f2 = ImageFont.truetype(FONT_REG, 30)
    f3 = ImageFont.truetype(FONT_BOLD, 44)
    d.text((256, 700), "霓虹可乐", font=f1, fill=(255, 245, 250), anchor="mm")
    d.text((256, 800), "NEON COLA", font=ImageFont.truetype(FONT_BOLD, 64), fill=(255, 40, 150), anchor="mm")
    d.text((256, 860), "冰镇 · 合成咖啡因 · 零糖", font=f3, fill=(120, 240, 240), anchor="mm")
    d.text((256, 950), "SECTOR 09 BOTTLING CO.", font=f2, fill=(200, 200, 215), anchor="mm")

    arr = np.array(img, dtype=np.float64) / 255.0
    arr = _scanlines(arr, 4, 0.12)
    arr = _halftone(arr, 5, 0.13)
    arr = _add_noise_layer(arr, 25002, 0.06, 45)
    arr = _grunge_poster(arr, 25003, 0.28)
    arr[..., 1] *= 0.99
    save_rgb("poster_3.png", arr, min_val=4.0 / 255.0)


# ================================================================ neon signs
def _neon_sign(W, H, chars, color, seed, sub_en="", border=True):
    # 深色底板
    base = _poster_base(W, H, seed, (0.065, 0.066, 0.078), (0.028, 0.030, 0.040))
    base *= 1.0
    # 底板竖向金属压条
    base[:, :10] *= 1.35
    base[:, -10:] *= 0.7
    base[:, 26:30] *= 0.6
    base[:, -30:-26] *= 0.6
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    if border:
        d.rectangle([6, 6, W - 7, H - 7], outline=tuple(int(c * 255) for c in color), width=4)
    # 竖排文字
    n = len(chars)
    fs = min(int(W * 0.66), int(H / (n + 1.4) * 1.15))
    f = ImageFont.truetype(FONT_BOLD, fs)
    ys = np.linspace(H * 0.21, H * 0.72, n) if n > 1 else [H * 0.36]
    text_layer = Image.new("L", (W, H), 0)
    td = ImageDraw.Draw(text_layer)
    for ch, y in zip(chars, ys):
        td.text((W / 2, y), ch, font=f, fill=255, anchor="mm")
    tmask = np.array(text_layer, dtype=np.float64) / 255.0
    if sub_en:
        d.text((W / 2, H - 26), sub_en, font=ImageFont.truetype(FONT_REG, max(12, W // 18)),
               fill=tuple(int(c * 255) for c in color), anchor="mm")
    arr = np.array(img, dtype=np.float64) / 255.0
    glow = blur(tmask, 4) * 1.0 + blur(tmask, 10) * 0.8 + blur(tmask, 22) * 0.5
    col = np.array(color)
    tube = col * 0.80 + 0.28
    arr = arr * (1 - 0.92 * tmask[..., None]) + np.clip(tube, 0, 1)[None, None, :] * tmask[..., None]
    arr = arr + col[None, None, :] * glow[..., None] * 1.15
    arr = np.clip(arr, 0, 1)
    arr = _grunge_poster(arr, seed + 5, 0.18)
    # 底板脏污/划痕
    arr = _scanlines(arr, 4, 0.05)
    return arr


def build_signs():
    a = _neon_sign(256, 1024, "拉面", (1.0, 0.20, 0.55), 26001, sub_en="RAMEN")
    save_rgb("sign_vertical_1.png", a, min_val=3.0 / 255.0)
    b = _neon_sign(256, 1024, "义体", (0.25, 0.95, 1.0), 26011, sub_en="CHROME")
    save_rgb("sign_vertical_2.png", b, min_val=3.0 / 255.0)

    # 横向招牌
    W, H = 1024, 256
    base = _poster_base(W, H, 26021, (0.035, 0.038, 0.05), (0.015, 0.018, 0.025))
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    magenta = (255, 45, 160)
    cyan = (60, 240, 255)
    d.rectangle([8, 8, W - 9, H - 9], outline=(255, 45, 160), width=4)
    d.rectangle([18, 18, W - 19, H - 19], outline=(50, 120, 140), width=2)
    f1 = ImageFont.truetype(FONT_BOLD, 96)
    f2 = ImageFont.truetype(FONT_REG, 30)
    tl = Image.new("L", (W, H), 0)
    td = ImageDraw.Draw(tl)
    td.text((300, 118), "第九街区", font=f1, fill=255, anchor="mm")
    td.text((820, 104), "OPEN", font=ImageFont.truetype(FONT_BOLD, 54), fill=255, anchor="mm")
    td.text((820, 164), "24H", font=ImageFont.truetype(FONT_BOLD, 54), fill=255, anchor="mm")
    tmask = np.array(tl, dtype=np.float64) / 255.0
    arr = np.array(img, dtype=np.float64) / 255.0
    glow = blur(tmask, 5) * 0.9 + blur(tmask, 12) * 0.6
    arr = arr * (1 - 0.92 * tmask[..., None])
    arr[..., 0] += 1.0 * tmask
    arr[..., 1] += 0.28 * tmask
    arr[..., 2] += 0.65 * tmask
    arr += np.array([1.0, 0.30, 0.62])[None, None, :] * glow[..., None] * 0.8
    arr = np.clip(arr, 0, 1)
    arr = _grunge_poster(arr, 26022, 0.16)
    save_rgb("sign_horizontal_1.png", arr, min_val=3.0 / 255.0)


# ================================================================ graffiti
def build_graffiti():
    S = 512
    img = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONT_BOLD, 104)
    d.text((S / 2, 300), "NO", font=f, fill=255, anchor="mm")
    d.text((S / 2, 416), "FUTURE", font=ImageFont.truetype(FONT_BOLD, 92), fill=255, anchor="mm")
    # 抽象符号 (分布在文字四周, 不压字)
    d.arc([22, 40, 168, 186], start=15, end=300, fill=255, width=14)
    d.line([(340, 54), (470, 54), (470, 168)], fill=255, width=12)
    d.line([(34, 480), (120, 452), (176, 500)], fill=255, width=10)
    d.ellipse([398, 496, 486, 584], outline=255, width=10)
    d.line([(70, 230), (150, 212)], fill=255, width=6)
    mask = np.array(img, dtype=np.float64) / 255.0

    # 喷漆质感: 边缘打散 + 溢漆
    n = fbm(S, 9, 4, 27001)
    edge = blur(mask, 1)
    spray = mask * (0.55 + 0.55 * n)
    spray = np.clip(spray + (edge - mask) * (0.4 + 0.6 * n), 0, 1)
    overspray = smoothstep(0.55, 0.75, fbm(S, 20, 3, 27002)) * blur(mask, 4) * 0.8
    alpha = np.clip(spray * 0.92 + overspray, 0, 1)
    alpha *= (1.0 - 0.35 * smoothstep(0.65, 0.85, fbm(S, 6, 3, 27003)))

    # 颜色: 洋红主色 + 青色偏移轮廓
    shift = 4
    cyan_mask = np.roll(np.roll(mask, shift, 0), shift, 1)
    rgb = np.zeros((S, S, 3))
    rgb += np.array([0.95, 0.10, 0.52])[None, None, :] * (mask * 0.85)[..., None]
    rgb += np.array([0.05, 0.85, 0.95])[None, None, :] * (np.clip(cyan_mask - mask, 0, 1) * 0.6)[..., None]
    rgb += np.array([1.0, 0.75, 0.9])[None, None, :] * (smoothstep(0.75, 0.95, n) * mask * 0.3)[..., None]
    rgb = np.clip(rgb, 0, 1)
    # 露底处降低 alpha
    alpha *= (1.0 - 0.35 * smoothstep(0.7, 0.9, fbm(S, 30, 3, 27004)))
    save_rgba("graffiti_1.png", rgb, alpha)


# ================================================================ registry
JOBS = {
    "asphalt": build_asphalt,
    "puddle": build_puddle,
    "concrete": build_concrete,
    "metal": build_metal,
    "rust": build_rust,
    "brick": build_brick,
    "tile": build_tile,
    "container": build_container,
    "wood": build_wood,
    "glow": build_glow,
    "rain": build_rain,
    "spark": build_spark,
    "smoke": build_smoke,
    "hole": build_hole,
    "static": build_static,
    "noise": build_noise_tex,
    "caution": build_caution,
    "facade_office": build_facade_office,
    "facade_apartment": build_facade_apartment,
    "facade_shop": build_facade_shop,
    "poster1": build_poster1,
    "poster2": build_poster2,
    "poster3": build_poster3,
    "signs": build_signs,
    "graffiti": build_graffiti,
}


def build_preview():
    files = sorted(f for f in os.listdir(OUT) if f.lower().endswith(".png"))
    if not files:
        return
    cols = 8
    tw, th, pad = 150, 150, 10
    label_h = 20
    rows = (len(files) + cols - 1) // cols
    W = cols * (tw + pad) + pad
    H = rows * (th + label_h + pad) + pad + 26
    sheet = Image.new("RGB", (W, H), (18, 20, 24))
    dr = ImageDraw.Draw(sheet)
    try:
        f_big = ImageFont.truetype(FONT_BOLD, 18)
        f = ImageFont.truetype(FONT_REG, 11)
    except Exception:
        f_big = f = ImageFont.load_default()
    dr.text((pad, 6), "NEON RAIN — texture atlas (%d files)" % len(files),
            font=f_big, fill=(210, 230, 245))
    y0 = 30
    for i, fn in enumerate(files):
        r, c = divmod(i, cols)
        x = pad + c * (tw + pad)
        y = y0 + r * (th + label_h + pad)
        try:
            im = Image.open(os.path.join(OUT, fn))
        except Exception:
            continue
        if im.mode == "RGBA":
            bg = Image.new("RGB", im.size, (30, 34, 40))
            bg.paste(im, (0, 0), im)
            im = bg
        im = im.convert("RGB")
        im.thumbnail((tw, th), Image.LANCZOS)
        sheet.paste(im, (x + (tw - im.width) // 2, y + (th - im.height) // 2))
        dr.text((x + 2, y + th + 3), fn[:24], font=f, fill=(150, 165, 180))
    sheet.save(os.path.join(TOOLS, "tex_preview.png"), optimize=True)


def main():
    global ONLY
    args = [a for a in sys.argv[1:] if not a.startswith("-")]
    ONLY = args[0].lower() if args else None
    for name, fn in JOBS.items():
        if ONLY and ONLY not in name:
            continue
        print("[gen] %-12s" % name, end="  ", flush=True)
        fn()
        print("ok")
    print()
    print("%-32s %5s %5s %3s %9s  %-22s %s" % ("file", "w", "h", "ch", "bytes", "mean", "seam x/y (ratio)"))
    print("-" * 104)
    for r in REPORT:
        m = " ".join("%.3f" % v for v in r["means"])
        print("%-32s %5d %5d %3d %9d  %-22s %.4f/%.4f (%.2f/%.2f) %s" % (
            r["name"], r["w"], r["h"], r["ch"], r["bytes"], m,
            r["seam_x"], r["seam_y"], r["ratio_x"], r["ratio_y"], r["mode"]))
    print("-" * 104)
    print("files: %d   total: %.2f MB" % (len(REPORT), sum(r["bytes"] for r in REPORT) / 1048576.0))
    bad = [r for r in REPORT if r["ratio_x"] > 1.9 or r["ratio_y"] > 1.9]
    if bad:
        print("!! seam warning:", ", ".join("%s(%.2f/%.2f)" % (b["name"], b["ratio_x"], b["ratio_y"]) for b in bad))
    if not ONLY or ONLY in ("all", "preview"):
        build_preview()
        print("preview -> tools/tex_preview.png")


if __name__ == "__main__":
    main()
