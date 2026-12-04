import html
import sys

# Notes under an action: "tag: text" segments joined by " · ". Tags: hold, stick, picker, tuicr.
DEFAULT = {
 "L2":("Hold: Rex layer",""), "L1":("Previous tab","tuicr: previous file"), "Create":("Copy Claude reply","picker: copy row · tuicr: copy review"),
 "UpDown":("Arrow keys","hold: repeat"),"LeftRight":("Arrow keys","hold: repeat"),
 "L3":("Open picker","stick: scroll"),
 "R2":("Hold: push-to-talk",""), "R1":("Next tab","tuicr: next file"), "Options":("Claude mode","tuicr: file reviewed"),
 "Tri":("Activity sidebar","tuicr: comment on line"),"Cir":("Esc · cancel",""),"X":("Enter · accept","hold: Ctrl+Enter"),"Sq":("Backspace","hold: repeat"),
 "R3":("Quake terminal","stick: switch window"),
 "Touch":("Click: hands-free dictation",""),
}
L2 = {
 "L2":("Held",""), "L1":("Move tab forward","tuicr: cycle focus"), "Create":("Zoom pane",""),
 "UpDown":("Previous / next session",""),"LeftRight":("Previous / next pane",""),
 "L3":("Insert path…",""),
 "R2":("Split down","picker: open below · tuicr: next comment"), "R1":("Split right","picker: open right · tuicr: next hunk"), "Options":("Float pane","tuicr: jump to file"),
 "Tri":("Go to Anything…","tuicr: review comment"),"Cir":("Close pane",""),"X":("New tab","picker: open in tab"),"Sq":("Close tab",""),
 "R3":("Go to directory…",""),
 "Touch":("not used",""),
}
FOOT_DEFAULT = "Picker = the rex-open list (L3). tuicr = the terminal code reviewer. DualSense is a trademark of Sony Interactive Entertainment Inc.; DualRex is not affiliated with Sony."
FOOT_L2 = "Hold L2, then press a button. Without L2 every button goes back to page 1. DualSense is a trademark of Sony Interactive Entertainment Inc.; DualRex is not affiliated with Sony."

# Controller is drawn in local units (x=0 is the centre line), then placed with S/OX/OY.
S, OX, OY = 0.8, 500, 160
def G(x, y): return (OX + x*S, OY + y*S)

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

def both(d, attrs):
    return f'<path d="{d}" {attrs}/><path d="{d}" transform="scale(-1 1)" {attrs}/>'

SHELL = ("M-1 42 L100 42 C116 42 122 40 136 40 L236 40 C268 40 284 60 290 94 C300 160 316 250 314 326 "
         "C313 378 296 414 262 414 C236 414 222 392 210 364 C190 316 172 280 132 268 C100 262 40 262 -1 262")
PANEL = "M-1 42 L106 42 L101 132 C100 158 146 160 148 206 C156 262 214 330 244 412 L200 440 L-1 440"
BUMPER = "M136 62 C138 30 150 22 180 22 L232 22 C264 22 282 42 286 70 L240 100 Z"
TRIGGER = "M152 42 C152 8 162 0 190 0 L226 0 C256 0 270 14 276 42 Z"
DX, FX, CY = -206, 206, 128   # d-pad centre, face-button centre, their shared height
SX, SY = 100, 214             # stick centres at ±SX

def controller(hold):
    line = f'stroke="{INK}" stroke-width="1.8" stroke-linejoin="round"'
    s = ['<defs><clipPath id="shell">' + both(SHELL, "") + '</clipPath></defs>']
    s.append(f'<path d="{TRIGGER}" fill="#e9e9e6" {line}/>')
    if hold:
        s.append(f'<path d="{TRIGGER}" transform="scale(-1 1)" fill="#ffd400" stroke="{INK}" stroke-width="3.2" stroke-linejoin="round"/>')
    else:
        s.append(f'<path d="{TRIGGER}" transform="scale(-1 1)" fill="#e9e9e6" {line}/>')
    s.append(both(BUMPER, f'fill="#f7f7f5" {line}'))
    s.append(both(SHELL, f'fill="#fff" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"'))
    s.append('<g clip-path="url(#shell)">' + both(PANEL, 'fill="#232528"') + '</g>')
    s.append(both(SHELL, f'fill="none" stroke="{INK}" stroke-width="2.4" stroke-linejoin="round"'))
    for x, t in ((-190, "L"), (190, "R")):
        s.append(f'<text x="{x}" y="15.5" class="cap">{t}2</text><text x="{x}" y="35.5" class="cap">{t}1</text>')
    # touchpad + light bars
    s.append('<path d="M-91 48 Q-96 48 -96 54 L-91 128 Q-90 142 -76 142 L76 142 Q90 142 91 128 L96 54 Q96 48 91 48 Z" fill="#fff" stroke="#000" stroke-width="1.4"/>')
    s.append(both("M101.2 47 L96.6 130", 'fill="none" stroke="#7fb6f2" stroke-width="2.6" stroke-linecap="round"'))
    # create / options
    s.append(f'<rect x="-127" y="61" width="10" height="19" rx="5" transform="rotate(-9 -122 70)" fill="#fff" {line}/>')
    s.append(f'<rect x="117" y="61" width="10" height="19" rx="5" transform="rotate(9 122 70)" fill="#fff" {line}/>')
    s.append('<path d="M-139 57 v-6 M-144 58.5 l-3.5 -4.5 M-134 58.5 l3.5 -4.5" stroke="#555" stroke-width="1.5" stroke-linecap="round"/>')
    s.append('<path d="M134 51 h10 M134 54.5 h10 M134 58 h10" stroke="#555" stroke-width="1.5" stroke-linecap="round"/>')
    # d-pad: four separate buttons
    s.append(f'<circle cx="{DX}" cy="{CY}" r="56" fill="none" stroke="#d9d9d6" stroke-width="1.2"/>')
    for rot in (0, 90, 180, 270):
        s.append(f'<g transform="translate({DX} {CY}) rotate({rot})"><path d="M-12.5 -46 L12.5 -46 L12.5 -23 L0 -10 L-12.5 -23 Z" fill="#fff" {line}/>'
                 '<path d="M0 -40 L5 -32 L-5 -32 Z" fill="#666"/></g>')
    # face buttons
    s.append(f'<circle cx="{FX}" cy="{CY}" r="62" fill="none" stroke="#d9d9d6" stroke-width="1.2"/>')
    for sym, (dx, dy) in (("tri",(0,-37)),("cir",(37,0)),("x",(0,37)),("sq",(-37,0))):
        s.append(face(sym, FX+dx, CY+dy))
    # sticks
    for x in (-SX, SX):
        s.append(f'<circle cx="{x}" cy="{SY}" r="42" fill="#121315" stroke="#6d7075" stroke-width="1"/>'
                 f'<circle cx="{x}" cy="{SY}" r="36" fill="#3a3d42" stroke="#b9bcc0" stroke-width="1.4"/>'
                 f'<circle cx="{x}" cy="{SY}" r="26" fill="#2b2d31" stroke="#8e9196" stroke-width="1.1"/>')
    # speaker grille, PS, mic mute
    for row, n in ((168, 5), (176, 6), (184, 5)):
        for i in range(n):
            s.append(f'<circle cx="{(i-(n-1)/2)*8}" cy="{row}" r="1.5" fill="#9a9da2"/>')
    s.append(f'<circle cx="0" cy="214" r="12.5" fill="#17181a" stroke="#c9cbce" stroke-width="1.3"/><text x="0" y="217.6" class="ps">PS</text>')
    s.append('<rect x="-12" y="238" width="24" height="9" rx="4.5" fill="#17181a" stroke="#c9cbce" stroke-width="1.2"/>')
    s.append('<path d="M-3.5 242.5 h7" stroke="#c9cbce" stroke-width="1.2" stroke-linecap="round"/>')
    return f'<g transform="translate({OX} {OY}) scale({S})">{"".join(s)}</g>'

# key, side, display name (or face glyph), anchor in local units, label row y, route
# routes: v = across then straight down, d = across then 45° to the button, h = straight across
ROWS = [
 ("Create",   "L", "Create",           (-122, 62),      76, "v"),
 ("L2",       "L", "L2",               (-214, 1),      132, "v"),
 ("L1",       "L", "L1",               (-276, 52),     188, "d"),
 ("UpDown",   "L", "D-pad ↑ ↓",        (DX-12.5, 96), None, "h"),
 ("LeftRight","L", "D-pad ← →",        (DX-46, CY),    306, "d"),
 ("Options",  "R", "Options",          (122, 62),       76, "v"),
 ("R2",       "R", "R2",               (214, 1),       132, "v"),
 ("R1",       "R", "R1",               (276, 52),      188, "d"),
 ("Tri",      "R", "tri",              (FX+17, CY-37), 244, "d"),
 ("Cir",      "R", "cir",              (FX+54, CY),    284, "d"),
 ("X",        "R", "x",                (FX+17, CY+37), 324, "d"),
 ("Sq",       "R", "sq",               (FX-37, CY+17), 368, "v"),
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
         '<svg viewBox="0 0 1000 530" class="diagram">', controller(hold)]
    for key, side, name, anchor, row, route in ROWS:
        s.append(callout(key, side, name, anchor, row, route, m, hold))
    for key, sign, anc in (("L3", -1, "end"), ("R3", 1, "start")):   # stick labels sit between the grips
        sx, sy = G(sign*SX, SY+42)
        s.append(lead([(sx, 388), (sx, sy)]))
        s.append(text_block(500 + sign*9, 414, anc, f"{key} (press stick)", *m[key]))
    s.append(lead([(500, 58 if m["Touch"][1] else 42), G(0, 60)]))
    s.append(text_block(500, 30, "middle", "Touchpad", *m["Touch"]))
    s.append(f'</svg><footer>{html.escape(foot)}</footer></section>')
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
.cap { font-size: 12px; font-weight: 700; text-anchor: middle; fill: #1b1c1e; letter-spacing: .04em; }
.ps { font-size: 9.5px; font-weight: 700; text-anchor: middle; fill: #e4e5e7; }
footer { font-size: 9.5pt; font-weight: 500; color: #3c3e41; border-top: 0.3mm solid #b9bbbe; padding-top: 2.5mm; }
"""

doc = f"""<!doctype html><html><head><meta charset="utf-8"><title>DualRex controls</title><style>{CSS}</style></head><body>
{page(1, "Default", DEFAULT, False, FOOT_DEFAULT)}
{page(2, "Hold L2 +", L2, True, FOOT_L2)}
</body></html>"""
open(sys.argv[1], "w").write(doc)
