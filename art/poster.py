"""Збирає постер гри: фігури, підлогу й написи у стилі самої гри.

  py art/poster.py                 пише art/poster.html (далі art/render.ps1 робить із нього poster.png)
  py art/poster.py <тека>          ще й кладе в теку файли полотна Claude Design: project/Main.dc.html і project/canvas.json

Макет: https://claude.ai/artifact/9pzRbWNKLngW59mQT86tjj
"""
import json
import math
import random
import sys
from pathlib import Path

HERE = Path(__file__).parent
P = {"w": dict(side="url(#g-ws)", top="#efe4cb", tside="url(#g-wts)", ttop="#efc877", body="#e0d3ba", hi="#efe4cb", trim="#d6aa54", ball="url(#g-wr)"),
     "b": dict(side="url(#g-bs)", top="#6a5c5e", tside="url(#g-bts)", ttop="#cf5a56", body="#4a4042", hi="#6a5c5e", trim="#a83c3c", ball="url(#g-br)")}
f = lambda v: ("%.1f" % v).rstrip("0").rstrip(".")
def p(d, fill): return '<path d="%s" fill="%s"></path>' % (d, fill)
def ell(r, y, fill):
    ry = r * 0.36
    return p("M%s %sA%s %s 0 1 0 %s %sA%s %s 0 1 0 %s %sZ" % (f(-r), f(y), f(r), f(ry), f(r), f(y), f(r), f(ry), f(-r), f(y)), fill)
def ring(r, yt, yb, c, trim=False):
    ry = r * 0.36
    s = p("M%s %sL%s %sA%s %s 0 0 0 %s %sL%s %sZ" % (f(-r), f(yt), f(-r), f(yb), f(r), f(ry), f(r), f(yb), f(r), f(yt)), c["tside" if trim else "side"])
    return s + ell(r, yt, c["ttop" if trim else "top"])
def cone(r0, y0, r1, y1, c, top=True):
    s = p("M%s %sL%s %sL%s %sL%s %sA%s %s 0 0 1 %s %sZ" % (f(-r0), f(y0), f(-r1), f(y1), f(r1), f(y1), f(r0), f(y0), f(r0), f(r0*0.36), f(-r0), f(y0)), c["side"])
    return s + (ell(r1, y1, c["top"]) if top else "")
def base(c, k=1.0):
    return ring(28*k, -6.5*k, 0, c) + ring(24.4*k, -10.2*k, -6.5*k, c, True) + ring(20.4*k, -16.7*k, -10.2*k, c) + ring(19*k, -23.2*k, -16.7*k, c)
def knight(c):
    return (base(c) + p("M-20 -24.2L-19 -63.2L-12 -74.4L-6 -63.2L-7 -24.2Z", c["trim"])
        + p("M-14.4 -23.2L-12.4 -65.1L-4 -79.1L7 -77.2L30 -61.4L29 -51.2L19 -48.4L7 -54.9L14 -23.2Z", c["body"])
        + p("M-14.4 -23.2L-12.4 -65.1L-4 -79.1L1 -78.1L-4 -57.7L-2 -23.2Z", c["hi"])
        + p("M-5 -77.2L-2 -88.4L3.6 -77.2Z", c["ttop"]) + p("M7.4 -67.9A2.6 2.6 0 1 0 12.6 -67.9A2.6 2.6 0 1 0 7.4 -67.9Z", c["ttop"]))
INK = "#2a2022"
def line(d, col, w): return '<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"></path>' % (d, col, w)
def dot(x, y, r, fill): return p("M%s %sA%s %s 0 1 0 %s %sA%s %s 0 1 0 %s %sZ" % (f(x-r), f(y), f(r), f(r), f(x+r), f(y), f(r), f(r), f(x-r), f(y)), fill)
def face(kind, x, y, k=1.0):
    q = lambda v: f(v*k)
    if kind == "smug":   # білий король: хитра усмішка
        return (dot(x-5.6*k, y, 2.3*k, INK) + dot(x+5.6*k, y, 2.3*k, INK) + dot(x-4.9*k, y-0.8*k, 0.8*k, "#ffffff") + dot(x+6.3*k, y-0.8*k, 0.8*k, "#ffffff")
            + line("M%s %sL%s %s" % (f(x-9*k), f(y-5.2*k), f(x-3*k), f(y-4*k)), INK, q(1.5)) + line("M%s %sL%s %s" % (f(x+3*k), f(y-4*k), f(x+9*k), f(y-5.2*k)), INK, q(1.5))
            + line("M%s %sQ%s %s %s %s" % (f(x-5*k), f(y+6*k), f(x+1*k), f(y+10.5*k), f(x+6.5*k), f(y+4.5*k)), INK, q(1.7)))
    if kind == "joy":    # білі пішаки: сміються
        return (line("M%s %sQ%s %s %s %s" % (f(x-7*k), f(y), f(x-4.6*k), f(y-3.6*k), f(x-2.2*k), f(y)), INK, q(1.6)) + line("M%s %sQ%s %s %s %s" % (f(x+2.2*k), f(y), f(x+4.6*k), f(y-3.6*k), f(x+7*k), f(y)), INK, q(1.6))
            + p("M%s %sQ%s %s %s %sZ" % (f(x-5*k), f(y+3.6*k), f(x), f(y+11*k), f(x+5*k), f(y+3.6*k)), "#8a2f2f"))
    if kind == "fear":   # чорний король: переляк
        return (dot(x-5.8*k, y, 3.9*k, "#ffffff") + dot(x+5.8*k, y, 3.9*k, "#ffffff") + dot(x-6.6*k, y+0.3*k, 1.5*k, INK) + dot(x+5*k, y+0.3*k, 1.5*k, INK)
            + line("M%s %sL%s %s" % (f(x-9.5*k), f(y-5.4*k), f(x-3.5*k), f(y-7.4*k)), "#f6eee0", q(1.4)) + line("M%s %sL%s %s" % (f(x+3.5*k), f(y-7.4*k), f(x+9.5*k), f(y-5.4*k)), "#f6eee0", q(1.4))
            + '<path d="M%s %sA%s %s 0 1 0 %s %sA%s %s 0 1 0 %s %sZ" fill="#2a0d10" stroke="#f6eee0" stroke-width="%s"></path>' % (f(x-3.2*k), f(y+8.6*k), q(3.2), q(3.8), f(x+3.2*k), f(y+8.6*k), q(3.2), q(3.8), f(x-3.2*k), f(y+8.6*k), q(0.9)))
    if kind == "ko":     # чорний пішак: збитий з ніг
        e = lambda cx: line("M%s %sL%s %sM%s %sL%s %s" % (f(cx-2*k), f(y-2*k), f(cx+2*k), f(y+2*k), f(cx+2*k), f(y-2*k), f(cx-2*k), f(y+2*k)), "#f6eee0", q(1.5))
        return e(x-4.8*k) + e(x+4.8*k) + line("M%s %sQ%s %s %s %sQ%s %s %s %s" % (f(x-4.5*k), f(y+6.5*k), f(x-2.2*k), f(y+4.5*k), f(x), f(y+6.5*k), f(x+2.2*k), f(y+8.5*k), f(x+4.5*k), f(y+6.5*k)), "#f6eee0", q(1.4))
def king(c, mood):
    return (base(c) + cone(15, -23.2, 10, -70, c, False) + ring(15, -74.5, -70, c, True) + cone(11.5, -74.5, 19, -104, c)
        + p("M-3 -104L-3 -133L3 -133L3 -104Z", c["trim"]) + p("M-10.5 -119L-10.5 -125.5L10.5 -125.5L10.5 -119Z", c["trim"])
        + face(mood, 0, -92.5, 0.92))
def pawn(c, mood):
    k = 0.8
    return (base(c, k) + cone(11, -18.6, 6.5, -48, c, False) + ring(11.5, -51.5, -48, c, True)
        + dot(0, -68, 16.5, c["ball"]) + face(mood, 0, -70.5, 1.05))
VB = {"knight": (-31, -92.1, 62, 102.5), "king": (-31, -136, 62, 146.5), "pawn": (-25, -87, 50, 95.5)}
def svg(kind, inner, cx, top, h, label=None, extra=""):
    x, y, w, hh = VB[kind]; wpx = h * w / hh
    a = 'role="img" aria-label="%s"' % label if label else 'aria-hidden="true"'
    return '<svg %s viewBox="%s %s %s %s" width="%s" height="%s" style="position: absolute; left: %spx; top: %spx; display: block; %s">%s</svg>' % (a, f(x), f(y), f(w), f(hh), f(wpx), f(h), f(cx - wpx/2), f(top), extra, inner)
def glow(cx, cy, rx, ry, rgb, a):
    return '<div aria-hidden="true" style="position: absolute; left: %spx; top: %spx; width: %spx; height: %spx; border-radius: 50%%; background: radial-gradient(closest-side, rgba(%s,%s) 0%%, rgba(%s,%s) 50%%, rgba(%s,0) 100%%)"></div>' % (f(cx-rx), f(cy-ry), f(2*rx), f(2*ry), rgb, a, rgb, a*0.4, rgb)
def marks(col, pts, L=34):
    d = "".join("M%s %sL%s %s" % (f(x), f(y), f(x + L*math.cos(math.radians(a))), f(y + L*math.sin(math.radians(a)))) for x, y, a in pts)
    return '<svg aria-hidden="true" viewBox="0 0 1920 1080" width="1920" height="1080" style="position: absolute; left: 0; top: 0; display: block"><path d="%s" fill="none" stroke="%s" stroke-width="9" stroke-linecap="round"></path></svg>' % (d, col)
def shadow(cx, cy, rx, ry, a=0.5):
    return '<div aria-hidden="true" style="position: absolute; left: %spx; top: %spx; width: %spx; height: %spx; border-radius: 50%%; background: radial-gradient(closest-side, rgba(18,6,34,%s) 0%%, rgba(18,6,34,%s) 55%%, rgba(18,6,34,0) 100%%)"></div>' % (f(cx-rx), f(cy-ry), f(2*rx), f(2*ry), a, a*0.6)
# підлога: шахівниця в перспективі
vx, vy, H = 960, -220, 700
zs = [1 + 0.28*k for k in range(7)]
floor = []
for k in range(6):
    z0, z1 = zs[k], zs[k+1]; y0, y1 = vy + H/z0, vy + H/z1
    for j in range(20):
        X0, X1 = -2720 + 272*j, -2720 + 272*(j+1)
        if vx + X1/z0 < 0 and vx + X1/z1 < 0: continue
        if vx + X0/z0 > 1920 and vx + X0/z1 > 1920: continue
        floor.append(p("M%s %sL%s %sL%s %sL%s %sZ" % (f(vx+X0/z0), f(y0), f(vx+X1/z0), f(y0), f(vx+X1/z1), f(y1), f(vx+X0/z1), f(y1)), "#f0d9b5" if (j+k) % 2 else "#a87852"))
yfar = vy + H/zs[6]
floor_svg = ('<svg aria-hidden="true" viewBox="0 0 1920 480" width="1920" height="480" style="position: absolute; left: 0; top: 600px; display: block"><defs><radialGradient id="fl-v" cx="0.5" cy="0.62" r="0.62"><stop offset="0" stop-color="#1a0a30" stop-opacity="0"></stop><stop offset="0.55" stop-color="#1a0a30" stop-opacity="0.25"></stop><stop offset="1" stop-color="#1a0a30" stop-opacity="0.85"></stop></radialGradient></defs>'
    + "".join(floor) + '<rect x="0" y="%s" width="1920" height="14" fill="#4a3021"></rect><rect x="0" y="%s" width="1920" height="%s" fill="url(#fl-v)"></rect></svg>' % (f(yfar-14), f(yfar-14), f(480-yfar+14)))
defs = '<svg aria-hidden="true" width="0" height="0" style="position: absolute"><defs>'
for i, (a, b, c) in {"w": ("#f6ecd6", "#e0d3ba", "#a89874"), "wt": ("#f4d592", "#d6aa54", "#8f6b2a"), "b": ("#7a6b6d", "#443b3d", "#1c1718"), "bt": ("#d9645f", "#a83c3c", "#641f20")}.items():
    defs += '<linearGradient id="g-%ss"><stop offset="0" stop-color="%s"></stop><stop offset="0.45" stop-color="%s"></stop><stop offset="1" stop-color="%s"></stop></linearGradient>' % (i, a, b, c)
    defs += '<radialGradient id="g-%sr" cx="0.35" cy="0.3" r="0.75"><stop offset="0" stop-color="%s"></stop><stop offset="0.5" stop-color="%s"></stop><stop offset="1" stop-color="%s"></stop></radialGradient>' % (i, a, b, c)
defs += '</defs></svg>'
zig = [(12, -92.1), (1, -77), (5, -63), (-1, -50), (8, -40), (-3, -24), (4, -13), (-6, 0), (-9, 10.4)]
zd = "M" + "L".join("%s %s" % (f(x), f(y)) for x, y in zig)
hero = ('<defs><clipPath id="cut"><path d="%sL40 10.4L40 -92.1Z"></path></clipPath></defs>' % zd + knight(P["b"]) + '<g clip-path="url(#cut)">' + knight(P["w"]) + '</g>'
    + '<path d="%s" fill="none" stroke="#b57bff" stroke-width="3.2" stroke-linejoin="round"></path><path d="%s" fill="none" stroke="#f3e8ff" stroke-width="1.1" stroke-linejoin="round"></path>' % (zd, zd)
    + '<path d="M6.6 -67.9A3.4 3.4 0 1 0 13.4 -67.9A3.4 3.4 0 1 0 6.6 -67.9Z" fill="#7d2deb"></path><path d="M8.8 -68.6A1.2 1.2 0 1 0 11.2 -68.6A1.2 1.2 0 1 0 8.8 -68.6Z" fill="#f3e8ff"></path>')
random.seed(7)
sparks = ""
for i in range(22):
    x = random.uniform(40, 720); y = random.uniform(30, 600)
    if 250 < x < 510 and y < 520: x += 300 if x > 380 else -230
    s = random.uniform(7, 20); col = random.choice(["#d9bfff", "#b57bff", "#f3e8ff"])
    sparks += p("M%s %sL%s %sL%s %sL%s %sZ" % (f(x), f(y-s), f(x+s*0.32), f(y), f(x), f(y+s), f(x-s*0.32), f(y)), col)
sparks_svg = '<svg aria-hidden="true" viewBox="0 0 760 640" width="760" height="640" style="position: absolute; left: 580px; top: 290px; display: block">%s</svg>' % sparks
def cone_light(left, w, skew):
    return '<div aria-hidden="true" style="position: absolute; left: %spx; top: 0; width: %spx; height: 900px; clip-path: polygon(%s%% 0, %s%% 0, 100%% 100%%, 0 100%%); background: linear-gradient(180deg, rgba(214,190,255,0.30) 0%%, rgba(214,190,255,0.10) 60%%, rgba(214,190,255,0) 100%%)"></div>' % (left, w, skew, skew + 14)
body = "".join([
    defs, cone_light(120, 620, 62), cone_light(650, 620, 43), cone_light(1180, 620, 24), floor_svg,
    glow(350, 640, 420, 330, "244,213,146", 0.34), glow(1545, 640, 400, 330, "217,100,95", 0.36),
    shadow(350, 900, 170, 42, 0.6), shadow(140, 962, 105, 24, 0.5), shadow(556, 958, 105, 24, 0.5), shadow(1520, 902, 175, 42, 0.6), shadow(1730, 962, 170, 30, 0.5),
    svg("king", king(P["w"], "smug"), 350, 352, 560, extra="filter: drop-shadow(0 0 3px #170a2e) drop-shadow(0 0 22px rgba(244,213,146,0.7))"),
    svg("pawn", pawn(P["w"], "joy"), 140, 612, 330, extra="transform: rotate(-9deg); transform-origin: 50% 95%; filter: drop-shadow(0 0 3px #170a2e) drop-shadow(0 0 22px rgba(244,213,146,0.7))"),
    svg("pawn", pawn(P["w"], "joy"), 556, 612, 330, extra="transform: rotate(8deg); transform-origin: 50% 95%; filter: drop-shadow(0 0 3px #170a2e) drop-shadow(0 0 22px rgba(244,213,146,0.7))"),
    marks("#f4d592", [(66, 640, -150), (112, 596, -108), (214, 598, -72), (486, 612, -110), (590, 604, -78), (646, 652, -34)]),
    svg("king", king(P["b"], "fear"), 1520, 350, 560, extra="transform: rotate(12deg); transform-origin: 50% 95%; filter: drop-shadow(0 0 2.5px #ff9a94) drop-shadow(0 0 24px rgba(217,100,95,0.75))"),
    svg("pawn", pawn(P["b"], "ko"), 1596, 650, 310, extra="transform: rotate(82deg); transform-origin: 50% 92%; filter: drop-shadow(0 0 2.5px #ff9a94) drop-shadow(0 0 24px rgba(217,100,95,0.75))"),
    marks("#ff9a94", [(1590, 322, -112), (1668, 338, -70), (1728, 392, -32), (1752, 468, 2)]),
    '<div aria-hidden="true" style="position: absolute; left: 610px; top: 786px; width: 700px; height: 156px; box-sizing: border-box; border-radius: 50%; border: 6px solid #b57bff; background: radial-gradient(closest-side, rgba(125,45,235,0.55) 0%, rgba(125,45,235,0.18) 70%, rgba(125,45,235,0) 100%); box-shadow: 0 0 36px 6px rgba(125,45,235,0.8)"></div>',
    '<div aria-hidden="true" style="position: absolute; left: 705px; top: 808px; width: 510px; height: 112px; box-sizing: border-box; border-radius: 50%; border: 3px solid #d9bfff"></div>',
    '<div aria-hidden="true" style="position: absolute; left: 560px; top: 250px; width: 800px; height: 720px; border-radius: 50%; background: radial-gradient(closest-side, rgba(157,92,255,0.55) 0%, rgba(125,45,235,0.22) 55%, rgba(125,45,235,0) 100%)"></div>',
    sparks_svg,
    svg("knight", hero, 960, 300, 620, label="A chess knight split in two: half white, half black, cracked by purple lightning", extra="filter: drop-shadow(0 0 26px rgba(181,123,255,0.8))"),
    '<h1 style="position: absolute; left: 0; top: 30px; width: 1920px; margin: 0; text-align: center; font: 700 236px/1 \'Grenze Gotisch\', serif; letter-spacing: 2px; color: #f4d592; text-shadow: 0 8px 0 #5c3a12, 0 14px 0 #24103f, 0 0 60px rgba(125,45,235,0.9)">Traitor Chess</h1>',
    '<p style="position: absolute; left: 50%; bottom: 30px; transform: translateX(-50%); margin: 0; padding: 14px 40px 16px; border-radius: 14px; background: #35175f; box-shadow: 0 0 0 3px #b57bff; white-space: nowrap; font: 700 50px/1.15 \'Titillium Web\', system-ui, sans-serif; color: #f6eee0">One enemy piece secretly works for you</p>',
])
html = '''<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Traitor Chess poster</title>
<script src="./support.js"></script>
</head>
<body>
<x-dc>
<helmet>
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Grenze+Gotisch:wght@700&family=Titillium+Web:wght@700&display=swap">
<style>
body{margin:0}
a{color:#e2b45a}a:hover{color:#f0cd86}
</style>
</helmet>
<div style="position: relative; width: 1920px; height: 1080px; box-sizing: border-box; overflow: hidden; background: radial-gradient(ellipse 980px 640px at 50%% 56%%, #5a2aa8 0%%, #35175f 48%%, #170a2e 100%%); color: #f6eee0">
%s
</div>
</x-dc>
<script type="text/x-dc" data-dc-script data-props='{"$preview":{"width":1920,"height":1080}}'>
class Component extends DCLogic {
  renderVals() { return {}; }
}
</script>
</body>
</html>
''' % body
# Окрема сторінка без рушія полотна: її знімає art/render.ps1.
plain = html
for part in ('<script src="./support.js"></script>\n', "<x-dc>\n", "</x-dc>\n", "<helmet>\n", "</helmet>\n"):
    assert part in plain, part
    plain = plain.replace(part, "")
plain = plain.replace("body{margin:0}", "body{margin:0;overflow:hidden}")
(HERE / "poster.html").write_text(plain, encoding="utf-8", newline="\n")
print("art/poster.html")

if len(sys.argv) > 1:
    out = Path(sys.argv[1]) / "project"
    out.mkdir(parents=True, exist_ok=True)
    (out / "Main.dc.html").write_text(html, encoding="utf-8", newline="\n")
    index = {"v": 3, "title": "Постер Traitor Chess", "launch": {"view": "canvas"}, "pages": [],
             "boards": {"Main.dc.html": {"x": 0, "y": 0, "w": 1920, "h": 1080, "title": "Poster 1920×1080"}},
             "order": ["Main.dc.html"], "notes": {}, "designSystems": []}
    (out / "canvas.json").write_text(json.dumps(index, ensure_ascii=False), encoding="utf-8", newline="\n")
    print(out)
