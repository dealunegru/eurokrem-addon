"""Turn the Grok source images in branding/source into Discord-ready files in branding/out.

Green backgrounds are removed by flood-filling only the green that touches the image border, so
green skin (orcs, trolls, goblins) inside the black outlines is kept. Run: python -I branding/build.py
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
SRC, OUT = os.path.join(HERE, "source"), os.path.join(HERE, "out")
os.makedirs(OUT, exist_ok=True)


def cut_green(img, enclosed=False, tol=70):
    """RGBA copy with the green background made transparent, edges despilled.

    Only green touching the border is removed, so green skin inside outlines survives. With
    enclosed=True (images without green skin), enclosed pockets of the exact background colour
    (between an arm and a sign, inside letter holes) go too."""
    a = np.asarray(img.convert("RGB")).astype(np.int32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    greenish = (g > 110) & (g - r > 45) & (g - b > 45)
    labels, _ = ndimage.label(greenish)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    bg = np.isin(labels, border[border > 0])
    if enclosed:
        ref = np.median(a[bg], axis=0)
        close = (np.abs(a - ref).sum(axis=2) < tol) & greenish
        lab2, n = ndimage.label(close)
        sizes = ndimage.sum(close, lab2, range(1, n + 1))
        bg |= np.isin(lab2, [i + 1 for i, s in enumerate(sizes) if s >= 4])
    bg = ndimage.binary_dilation(bg, iterations=1) & greenish | bg  # take the antialiased fringe too
    alpha = np.where(bg, 0, 255).astype(np.uint8)
    # soften the edge one pixel and pull green spill out of the outline
    edge = ndimage.binary_dilation(bg, iterations=2) & ~bg
    rgb = a.copy()
    spill = edge & (g > np.maximum(r, b))
    rgb[..., 1] = np.where(spill, np.maximum(r, b), g)
    alpha = np.where(edge, 200, alpha).astype(np.uint8)
    out = np.dstack([rgb.astype(np.uint8), alpha])
    return Image.fromarray(out, "RGBA")


def trim(img, pad=8):
    box = img.getchannel("A").point(lambda v: 255 if v > 20 else 0).getbbox()
    if not box:
        return img
    l, t, r, btm = box
    return img.crop((max(0, l - pad), max(0, t - pad), min(img.width, r + pad), min(img.height, btm + pad)))


def square(img, size):
    side = max(img.size)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(img, ((side - img.width) // 2, (side - img.height) // 2))
    return canvas.resize((size, size), Image.LANCZOS)


def src(name):
    return Image.open(os.path.join(SRC, name))


# server icon: 512 square
src("serveriicon.jpg").convert("RGB").resize((512, 512), Image.LANCZOS).save(os.path.join(OUT, "server-icon.png"))
# crest emoji from the icon
def cut_black(img):
    """RGBA copy with the near-black background touching the border made transparent."""
    a = np.asarray(img.convert("RGB")).astype(np.int32)
    dark = a.max(axis=2) < 28
    labels, _ = ndimage.label(dark)
    border = np.unique(np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]]))
    alpha = np.where(np.isin(labels, border[border > 0]), 0, 255).astype(np.uint8)
    return Image.fromarray(np.dstack([a.astype(np.uint8), alpha]), "RGBA")


square(src("serveriicon.jpg").convert("RGBA"), 128).save(os.path.join(OUT, "emoji-ek.png"))
# logo: transparent wordmark, trimmed
logo = trim(cut_green(src("logo.jpg"), enclosed=True), 16)
logo.save(os.path.join(OUT, "logo.png"))
logo.resize((logo.width * 640 // logo.height // 2 * 2 // 2, 320), Image.LANCZOS).save(os.path.join(OUT, "logo-small.png"))
# welcome image: 1920 wide jpg
ban = src("serverbanner.jpg").convert("RGB")
ban.resize((1920, round(ban.height * 1920 / ban.width)), Image.LANCZOS).save(os.path.join(OUT, "welcome.jpg"), quality=88)
# stickers: 320 square png, under 512 KB
for name, enclosed in (("chibi1", True), ("chibi2", False)):
    square(trim(cut_green(src(name + ".jpg"), enclosed)), 320).save(os.path.join(OUT, "sticker-" + name + ".png"), optimize=True)
# emojis: 128 square png
for name in ("ninjaloot", "wipe", "oom"):
    square(trim(cut_green(src(name + ".jpg"))), 128).save(os.path.join(OUT, "emoji-" + name + ".png"), optimize=True)

for f in sorted(os.listdir(OUT)):
    p = os.path.join(OUT, f)
    print(f"{f:28s} {Image.open(p).size}  {os.path.getsize(p) // 1024} KB")


# ---------------------------------------------------------------------------------------------
# Addon textures (Eurokrem/Media): power-of-two TGA files the game can load
# ---------------------------------------------------------------------------------------------
MEDIA = os.path.join(HERE, "..", "Eurokrem", "Media")
ADDON_SRC = os.path.join(SRC, "addon")


def fit(img, w, h):
    """Scale to fit inside w x h, centred on a transparent canvas of exactly w x h."""
    img = img.copy()
    img.thumbnail((w, h), Image.LANCZOS)
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    canvas.paste(img, ((w - img.width) // 2, (h - img.height) // 2), img)
    return canvas


if os.path.isdir(ADDON_SRC):
    def addon_src(name):
        return Image.open(os.path.join(ADDON_SRC, name))

    # window background: 512 square, shown cropped to the window's 3:2 shape (SetTexCoord in MainFrame)
    addon_src("ui-background.jpg").convert("RGBA").resize((512, 512), Image.LANCZOS).save(os.path.join(MEDIA, "background.tga"))
    # header plate: crop the plate and the top of the cloth, 512 x 256
    hdr = cut_green(addon_src("ui-header.jpg"), enclosed=True)
    hdr = trim(hdr, 4)
    hdr = hdr.crop((0, 0, hdr.width, int(hdr.height * 0.80)))
    fit(hdr, 512, 256).save(os.path.join(MEDIA, "header.tga"))
    # empty-state illustrations: 256 square; green skin and eyes stay (edge-only cut)
    # tol: how close to the background green an enclosed pocket must be to go; tight (25) where
    # green skin is near the background colour, None = edge-only (eyes or skin that must stay)
    # (measured: background pockets sit 7-33 from the edge green; troll skin 47-61, skeleton eyes 76-96)
    for name, tol in (("empty-boosts", 35), ("empty-helpers", 35), ("empty-crafters", 40),
                      ("empty-events", 70), ("empty-recruit", 40)):
        fit(trim(cut_green(addon_src(name + ".jpg"), tol is not None, tol or 70), 6), 256, 256).save(os.path.join(MEDIA, name + ".tga"))
    for f in sorted(os.listdir(MEDIA)):
        print(f"Media/{f:20s} {Image.open(os.path.join(MEDIA, f)).size}  {os.path.getsize(os.path.join(MEDIA, f)) // 1024} KB")
