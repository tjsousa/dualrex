import base64
import html
import sys
from pathlib import Path

# Notes under an action: "tag: text" segments joined by " · ". Tags: hold, stick, picker, tuicr.
DEFAULT = {
 "L2":("Hold: Rex layer",""), "L1":("Previous tab",""), "Create":("Cycle targets","This Mac → devices → This Mac"),
 "UpDown":("Arrow keys","hold: repeat"),"LeftRight":("Arrow keys","hold: repeat"),
 "L3":("Copy reply / selection","stick: scroll · picker: copy row · tuicr: copy review"),
 "R2":("Hold: push-to-talk",""), "R1":("Next tab",""), "Options":("Claude mode","tuicr: file reviewed"),
 "Tri":("Activity sidebar","tuicr: comment on line"),"Cir":("Esc · cancel",""),"X":("Enter · accept","hold: Ctrl+Enter"),"Sq":("Backspace","hold: repeat"),
 "R3":("Hands-free dictation","stick: switch window"),
 "Touch":("Local quake terminal",""),
}
L2 = {
 "L2":("Held",""), "L1":("Split down","picker: open below · tuicr: next comment"), "Create":("Zoom pane",""),
 "UpDown":("Previous / next session",""),"LeftRight":("Previous / next pane",""),
 "L3":("Rex picker","stick: move tab ←/↑ back · →/↓ forward"),
 "R2":("Show CheatSheet",""), "R1":("Split right","picker: open right · tuicr: next hunk"), "Options":("Float pane","tuicr: jump to file"),
 "Tri":("Go to Anything…","tuicr: review comment"),"Cir":("Close pane",""),"X":("New tab","picker: open in tab"),"Sq":("Close tab",""),
 "R3":("Go to directory…","stick: move pane ← ↑ → ↓"),
 "Touch":("Rex Quick Input",""),
}
FOOT_DEFAULT = "Process notes apply to detected fzf and tuicr terminals. L2+L3 opens Rex’s built-in picker. DualSense is a trademark of Sony Interactive Entertainment Inc.; DualRex is not affiliated with Sony."
FOOT_L2 = "Hold L2, then press a button. Without L2 every button goes back to page 1. DualSense is a trademark of Sony Interactive Entertainment Inc.; DualRex is not affiliated with Sony."

# Anchors use the photo's coordinates normalized to 1000 pixels wide.
def G(x, y): return (250 + x * 0.5, 160 + y * 0.5)

INK = "#1b1c1e"
PS_COLOR = {"tri":"#1d9a74","cir":"#d6323d","x":"#3b72dc","sq":"#cf4fa6"}

def face(sym, cx, cy, r=17, sw=2.4):
    c, k = PS_COLOR[sym], r*0.48
    s = f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="#fff" stroke="{INK}" stroke-width="1.5"/>'
    a = f'fill="none" stroke="{c}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round"'
    if sym=="tri": s += f'<path d="M{cx} {cy-k*1.1} L{cx+k*1.1} {cy+k*0.75} L{cx-k*1.1} {cy+k*0.75} Z" {a}/>'
    if sym=="cir": s += f'<circle cx="{cx}" cy="{cy}" r="{k}" {a}/>'
    if sym=="x":   s += f'<path d="M{cx-k*.9} {cy-k*.9} L{cx+k*.9} {cy+k*.9} M{cx+k*.9} {cy-k*.9} L{cx-k*.9} {cy+k*.9}" {a}/>'
    if sym=="sq":  s += f'<rect x="{cx-k*.85}" y="{cy-k*.85}" width="{k*1.7}" height="{k*1.7}" {a}/>'
    return s

PHOTO = base64.b64encode(Path(__file__).with_name("dualsense-front.jpg").read_bytes()).decode("ascii")

def controller():
    return f'<image x="250" y="160" width="500" height="{500 * 3400 / 4700}" href="data:image/jpeg;base64,{PHOTO}"/>'

# key, side, display name (or face glyph), photo anchor, label row y, route
# L2/R2 sit behind the shoulders and are hidden in this front view.
ROWS = [
 ("Create",   "L", "Create",           (294, 72),  76, "v"),
 ("L2",       "L", "L2 · rear trigger",(205, 39), 132, "v"),
 ("L1",       "L", "L1 · shoulder",    (180, 55), 180, "d"),
 ("UpDown",   "L", "D-pad ↑ ↓",        (210,130), None, "h"),
 ("LeftRight","L", "D-pad ← →",        (165,175), 306, "d"),
 ("Options",  "R", "Options",          (725, 72),  76, "v"),
 ("R2",       "R", "R2 · rear trigger",(800, 39), 132, "v"),
 ("R1",       "R", "R1 · shoulder",    (830, 55), 188, "d"),
 ("Tri",      "R", "tri",              (820,110), 244, "d"),
 ("Cir",      "R", "cir",              (890,175), 284, "d"),
 ("X",        "R", "x",                (825,240), 324, "d"),
 ("Sq",       "R", "sq",               (735,195), 368, "v"),
]
TXL, TXR = 215, 785

def lead(pts):
    d = "M" + " L".join(f"{x:.1f} {y:.1f}" for x, y in pts)
    ax, ay = pts[-1]
    return (f'<path d="{d}" class="halo"/><path d="{d}" class="lead"/>'
            f'<circle cx="{ax:.1f}" cy="{ay:.1f}" r="3.2" fill="{INK}" stroke="#fff" stroke-width="1.2"/>')

def text_block(x, y, anchor, name, act, sub, held=False):
    e = html.escape
    s = f'<text x="{x}" y="{y-14}" text-anchor="{anchor}" class="name">{e(name)}</text>' if name else ""
    if held:
        s += f'<rect x="{x-52}" y="{y-11}" width="52" height="21" rx="4" fill="#ffd400" stroke="{INK}" stroke-width="1.6"/>'
        s += f'<text x="{x-26}" y="{y+5}" text-anchor="middle" class="act">{e(act)}</text>'
    else:
        cls = "act off" if act == "not used" else "act"
        s += f'<text x="{x}" y="{y+5}" text-anchor="{anchor}" class="{cls}">{e(act)}</text>'
    if sub:
        s += f'<text x="{x}" y="{y+21}" text-anchor="{anchor}" class="sub">{e(sub)}</text>'
    return s

def callout(key, side, name, anchor, row, route, m, hold):
    ax, ay = G(*anchor)
    y = ay if row is None else row
    sign = -1 if side == "L" else 1
    tx = TXL if side == "L" else TXR
    start = (tx - sign*8, y)
    if route == "h":   pts = [start, (ax, ay)]
    elif route == "v": pts = [start, (ax, y), (ax, ay)]
    else:              pts = [start, (ax + sign*abs(y-ay), y), (ax, ay)]
    act, sub = m[key]
    anc = "end" if side == "L" else "start"
    s = lead(pts)
    if name in PS_COLOR:
        s += face(name, tx+12, y, 11, 2) + text_block(tx+31, y, anc, "", act, sub)
    else:
        s += text_block(tx, y, anc, name, act, sub, held=hold and key == "L2")
    return s

def page(n, mode, m, hold, foot):
    s = [f'<section class="page{" hold" if hold else ""}"><header><h1>Controls</h1><div class="mode">{mode}</div>'
         f'<div class="pg">DualSense · {n} / 2</div></header>',
         '<svg viewBox="0 0 1000 590" class="diagram">', controller()]
    for key, side, name, anchor, row, route in ROWS:
        s.append(callout(key, side, name, anchor, row, route, m, hold))
    for key, sign, anc, x in (("L3", -1, "end", 375), ("R3", 1, "start", 675)):   # stick labels sit between the grips
        sx, sy = G(x, 330)
        s.append(lead([(sx, 524), (sx, sy)]))
        s.append(text_block(500 + sign*9, 550, anc, f"{key} (press stick)", *m[key]))
    s.append(lead([(500, 58 if m["Touch"][1] else 42), G(500, 60)]))
    s.append(text_block(500, 30, "middle", "Touchpad", *m["Touch"]))
    s.append(f'</svg><footer>{html.escape(foot)}'
             '<div class="credit">Photo: <a href="https://commons.wikimedia.org/wiki/File:Playstation_5_DualSense_controller_in_Midnight_Black,_2026-02-07_(front).jpg">Chris Woodrich / Wikimedia Commons</a>. '
             'Photo and annotated sheets: <a href="https://creativecommons.org/licenses/by-sa/4.0/">CC BY-SA 4.0</a>. '
             'Photo scaled; callouts added. Rear triggers are behind L1/R1.</div></footer></section>')
    return "".join(s)

CSS = """
@page { size: A4 landscape; margin: 0; }
* { box-sizing: border-box; }
html { -webkit-print-color-adjust: exact; print-color-adjust: exact; }
body { margin: 0; font-family: 'Avenir Next', 'Helvetica Neue', Helvetica, Arial, sans-serif; color: #1b1c1e; background: #fff; }
.page { width: 297mm; height: 210mm; padding: 13mm 14mm 11mm; display: flex; flex-direction: column; overflow: hidden; break-after: page; }
.page:last-child { break-after: auto; }
header { display: flex; align-items: center; gap: 5mm; border-bottom: 0.9mm solid #1b1c1e; padding-bottom: 3mm; }
h1 { margin: 0; font-size: 25pt; line-height: 1; font-weight: 700; letter-spacing: .06em; text-transform: uppercase; }
.mode { font-size: 10.5pt; font-weight: 700; letter-spacing: .08em; text-transform: uppercase; border: 0.5mm solid #1b1c1e; padding: 1.2mm 3mm 1mm; border-radius: 1.2mm; }
.hold .mode { background: #ffd400; }
.pg { margin-left: auto; font-size: 9pt; font-weight: 600; letter-spacing: .12em; text-transform: uppercase; color: #6b6d70; }
.diagram { flex: 1; min-height: 0; width: 100%; }
.lead { fill: none; stroke: #1b1c1e; stroke-width: 1; stroke-linejoin: round; }
.halo { fill: none; stroke: #fff; stroke-width: 3.4; stroke-linejoin: round; }
.name { font-size: 10.5px; font-weight: 600; fill: #6b6d70; text-transform: uppercase; letter-spacing: .1em; }
.act { font-size: 16px; font-weight: 700; fill: #1b1c1e; }
.act.off { font-weight: 500; font-style: italic; fill: #8c8e91; }
.sub { font-size: 11.5px; font-weight: 500; fill: #55575a; }
.credit { margin-top: 1.5mm; font-size: 8pt; color: #6b6d70; }
a { color: inherit; }
footer { font-size: 9.5pt; font-weight: 500; color: #3c3e41; border-top: 0.3mm solid #b9bbbe; padding-top: 2.5mm; }
"""

doc = f"""<!doctype html><html><head><meta charset="utf-8"><title>DualRex controls</title><style>{CSS}</style></head><body>
{page(1, "Default", DEFAULT, False, FOOT_DEFAULT)}
{page(2, "Hold L2 +", L2, True, FOOT_L2)}
</body></html>"""
open(sys.argv[1], "w").write(doc)
