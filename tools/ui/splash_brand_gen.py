"""Generate the splash brand drawable (product mark + wordmark + slogan) for every locale.

Sized for the Android API-31 splash icon slot: a 288-unit asset whose visible area is a
192-unit circle, so everything drawn must sit inside that circle. The slogan's point size
is chosen per locale by measuring the real outline bounds with fontTools.

Driven by tools/ui/generate-splash-brand.ps1 - do not call directly except when debugging.
"""
import argparse
import os
import re
import sys
import xml.etree.ElementTree as ET

from fontTools.ttLib import TTFont
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

VIEWPORT = 288.0
CIRCLE_R = 96.0
CENTRE = VIEWPORT / 2.0
FIT_MARGIN = 0.96

SLOGAN_FONT = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts", "georgiai.ttf")
SLOGAN_BASELINE = 207.0
SLOGAN_SIZES = [18, 17, 16, 15, 14, 13, 12]

MARK_BOX = 91.2
MARK_Y = 58.0
MARK_PIVOT_Y = MARK_Y + MARK_BOX / 2.0

WORDMARK_TEXT = "Tourist"
WORDMARK_BASELINE = 197.0
WORDMARK_SIZES = [21, 20, 19, 18, 17, 16]
WORDMARK_TRANSLATE_Y = -14.0

STRING_KEY = "splash_slogan"


def render_line(font_path, text, size, baseline_y):
    """Render one centred line; return (path data, bounds, width) or None."""
    font = TTFont(font_path)
    upm = font["head"].unitsPerEm
    cmap = font.getBestCmap()
    glyphs = font.getGlyphSet()
    hmtx = font["hmtx"]
    scale = size / upm

    width = 0.0
    for ch in text:
        gname = cmap.get(ord(ch))
        if gname is None:
            print(f"  no glyph for {ch!r} in {os.path.basename(font_path)}", file=sys.stderr)
            continue
        width += hmtx[gname][0] * scale

    pen_x = CENTRE - width / 2.0
    parts = []
    box = [float("inf"), float("inf"), float("-inf"), float("-inf")]
    for ch in text:
        gname = cmap.get(ord(ch))
        if gname is None:
            continue
        transform = (scale, 0, 0, -scale, pen_x, baseline_y)
        svg = SVGPathPen(glyphs, ntos=lambda v: f"{v:.1f}")
        glyphs[gname].draw(TransformPen(svg, transform))
        drawn = svg.getCommands()
        if drawn.strip():
            parts.append(drawn)
            bounds = BoundsPen(glyphs)
            glyphs[gname].draw(TransformPen(bounds, transform))
            if bounds.bounds:
                x0, y0, x1, y1 = bounds.bounds
                box = [min(box[0], x0), min(box[1], y0), max(box[2], x1), max(box[3], y1)]
        pen_x += hmtx[gname][0] * scale

    if not parts:
        return None
    return " ".join(parts), tuple(box), width


def inside_circle(bounds, dy=0.0):
    """A rectangle lies inside a circle exactly when all four of its corners do."""
    x0, y0, x1, y1 = bounds
    y0, y1 = y0 + dy, y1 + dy
    limit = CIRCLE_R * FIT_MARGIN
    for x in (x0, x1):
        for y in (y0, y1):
            if ((x - CENTRE) ** 2 + (y - CENTRE) ** 2) ** 0.5 > limit:
                return False
    return True


def fit_line(text, baseline_y=SLOGAN_BASELINE):
    """Largest candidate size whose outline fits the mask circle, or (None, None, w)."""
    widest = 0.0
    for size in SLOGAN_SIZES:
        rendered = render_line(SLOGAN_FONT, text, size, baseline_y)
        if rendered is None:
            return None, None, 0.0
        path_d, bounds, width = rendered
        widest = width
        if inside_circle(bounds):
            return size, path_d, width
    return None, None, widest


def fit_wordmark(font_path):
    """The wordmark at the largest size that fits the mask circle where the group translate puts it."""
    for size in WORDMARK_SIZES:
        rendered = render_line(font_path, WORDMARK_TEXT, size, WORDMARK_BASELINE)
        if rendered and inside_circle(rendered[1], WORDMARK_TRANSLATE_Y):
            return rendered[0]
    return None


def read_slogan(strings_path):
    """Read splash_slogan from a strings.xml file, or return None if absent."""
    try:
        root = ET.parse(strings_path).getroot()
    except ET.ParseError as exc:
        print(f"  cannot parse {strings_path}: {exc}", file=sys.stderr)
        return None
    for node in root.findall("string"):
        if node.get("name") == STRING_KEY:
            text = "".join(node.itertext()).strip()
            return text.strip('"').replace("\\'", "'")
    return None


def read_mark(mark_path):
    """The path elements of the master (PRODUCT-IDENTITY rule 33, TOURST-0097, TOURST-0112).

    The splash's mark group folds the master's fit into its translate constants, so the fit is checked, not read.
    """
    text = open(mark_path, encoding="utf-8").read()
    fits = re.findall(r'transform="([^"]+)"', text)
    if fits != ["translate(0 2)"]:
        raise ValueError(f"{mark_path}: expected transform translate(0 2), found {fits}")
    root = ET.fromstring(text)
    default_fill = "#FFFFFF"
    for elem in root.iter():
        if elem.tag.endswith("g") and elem.get("fill"):
            default_fill = elem.get("fill")
    shapes = []
    for elem in root.iter():
        if elem.tag.endswith("path"):
            d = elem.get("d")
            if not d:
                continue
            fill = elem.get("fill") or default_fill
            opacity = elem.get("fill-opacity") or "1"
            shapes.append((fill, opacity, d))
    if not shapes:
        raise ValueError(f"{mark_path}: no <path> elements found")
    return shapes


def build_xml(slogan_path, wordmark_path, mark):
    """Build the 288dp splash brand vector drawable XML."""
    mark_paths_xml = "\n".join(
        f"""                <path
                    android:fillColor="{fill}"
                    android:fillAlpha="{opacity}"
                    android:pathData="{d}" />"""
        for fill, opacity, d in mark
    )
    slogan_block = ""
    if slogan_path:
        slogan_block = f"""
        <group android:name="slogan">
            <path
                android:name="sloganPath"
                android:fillColor="@color/splash_slogan"
                android:fillAlpha="1"
                android:pathData="{slogan_path}" />
        </group>"""
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!--
    GENERATED by tools/ui/generate-splash-brand.ps1 (TOURST-0099, TOURST-0112) - do not hand-edit.
    Regenerate after changing the `{STRING_KEY}` string or the generator's layout constants.
    Splash-screen centre content: the Tourist circular plate (@color/launcher_background) with
    the mountain+sun mark (ic_launcher_foreground), the "Tourist" wordmark in Manrope ExtraBold,
    and the localized slogan. Sized for the API-31 splash icon slot: a 288dp asset whose content
    stays inside the 192dp mask circle.
-->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="288dp"
    android:height="288dp"
    android:viewportWidth="288"
    android:viewportHeight="288">
    <group android:name="splash">
        <group
            android:name="mark"
            android:pivotX="{CENTRE:g}"
            android:pivotY="{MARK_PIVOT_Y:.1f}">
            <path
                android:name="markPlate"
                android:fillColor="@color/launcher_background"
                android:fillAlpha="1"
                android:pathData="M144,58.0 A45.6,45.6 0 1,0 144,149.2 A45.6,45.6 0 1,0 144,58.0 Z" />
            <group
                android:scaleX="2.25"
                android:scaleY="2.25"
                android:translateX="117.0"
                android:translateY="81.1">
{mark_paths_xml}
            </group>
        </group>
        <group android:name="wordmark" android:translateY="{WORDMARK_TRANSLATE_Y}">
            <path
                android:name="wordmarkPath"
                android:fillColor="@color/splash_content"
                android:fillAlpha="1"
                android:pathData="{wordmark_path}" />
        </group>{slogan_block}
    </group>
</vector>
"""


def locale_of(values_dir):
    name = os.path.basename(values_dir)
    return "" if name == "values" else name[len("values-"):]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--res-root", required=True)
    ap.add_argument("--font", required=True)
    ap.add_argument("--mark", required=True)
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()

    try:
        mark = read_mark(args.mark)
    except (OSError, ValueError) as exc:
        print(f"FAIL {exc}", file=sys.stderr)
        return 1

    wordmark_path = fit_wordmark(args.font)
    if wordmark_path is None:
        print(f"FAIL the wordmark does not fit the mask circle at any size down to {WORDMARK_SIZES[-1]}",
              file=sys.stderr)
        return 1
    values_dirs = sorted(
        os.path.join(args.res_root, d)
        for d in os.listdir(args.res_root)
        if d == "values" or d.startswith("values-")
    )

    changed, failures = [], []
    for values_dir in values_dirs:
        strings_path = os.path.join(values_dir, "strings.xml")
        if not os.path.isfile(strings_path):
            continue
        slogan = read_slogan(strings_path)
        locale = locale_of(values_dir)
        if slogan is None:
            continue
        size, slogan_path, width = fit_line(slogan)
        if size is None:
            failures.append(
                f"{locale or 'default'}: {slogan!r} does not fit the mask circle at any "
                f"size down to {SLOGAN_SIZES[-1]} (widest run {width:.0f} units). "
                f"Shorten the translation."
            )
            continue
        target_dir = os.path.join(args.res_root, "drawable" if not locale else f"drawable-{locale}")
        target = os.path.join(target_dir, "ic_splash_app_brand.xml")
        xml = build_xml(slogan_path, wordmark_path, mark)
        current = open(target, encoding="utf-8").read() if os.path.isfile(target) else None
        if current == xml:
            continue
        changed.append(f"{locale or 'default'} (slogan size {size})")
        if not args.check:
            os.makedirs(target_dir, exist_ok=True)
            with open(target, "w", encoding="utf-8", newline="\n") as fh:
                fh.write(xml)

    for line in failures:
        print(f"FAIL {line}", file=sys.stderr)
    for line in changed:
        print(f"{'would write' if args.check else 'wrote'} {line}")
    if failures:
        return 1
    if args.check and changed:
        return 1
    if not changed:
        print("splash brand drawables are in sync")
    return 0


if __name__ == "__main__":
    sys.exit(main())
