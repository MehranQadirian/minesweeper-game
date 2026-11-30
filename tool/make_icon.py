"""Generates the app icon PNGs (needs Python + Playwright/Chromium).

  python3 tool/make_icon.py

Outputs into assets/icon/: icon.png (full-bleed), icon_win.png (rounded, for
Windows), icon_bg.png + icon_fg.png (Android adaptive icon layers).
"""
import pathlib
from playwright.sync_api import sync_playwright

OUT = pathlib.Path(__file__).resolve().parent.parent / "assets" / "icon"

DEFS = """
<defs>
  <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#7F90FF"/><stop offset="0.55" stop-color="#5A47E6"/><stop offset="1" stop-color="#3A1F9E"/>
  </linearGradient>
  <linearGradient id="tile" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#F0F3F9"/><stop offset="1" stop-color="#CFD6E4"/>
  </linearGradient>
  <linearGradient id="well" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#CBD3E6"/><stop offset="1" stop-color="#EDF0F8"/>
  </linearGradient>
  <radialGradient id="ball" cx="0.35" cy="0.3" r="0.8">
    <stop offset="0" stop-color="#5E73DA"/><stop offset="0.5" stop-color="#232F78"/>
    <stop offset="1" stop-color="#0A0F2E"/>
  </radialGradient>
  <linearGradient id="spike" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#2B3886"/><stop offset="1" stop-color="#0E1438"/>
  </linearGradient>
  <radialGradient id="core" cx="0.5" cy="0.5" r="0.5">
    <stop offset="0" stop-color="#E8FBFF"/><stop offset="0.45" stop-color="#7FD6FF"/>
    <stop offset="1" stop-color="#3D7BFF"/>
  </radialGradient>
  <linearGradient id="flag" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#FF7A7A"/><stop offset="1" stop-color="#D32046"/>
  </linearGradient>
  <filter id="b30" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="30"/></filter>
  <filter id="b18" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="18"/></filter>
  <filter id="b8" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="8"/></filter>
  <filter id="b16" x="-100%" y="-100%" width="300%" height="300%"><feGaussianBlur stdDeviation="16"/></filter>
  <clipPath id="wellClip"><circle cx="512" cy="512" r="272"/></clipPath>
  <radialGradient id="glow" cx="0.3" cy="0.25" r="0.7">
    <stop offset="0" stop-color="#FFFFFF" stop-opacity="0.35"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="rim" cx="0.74" cy="0.82" r="0.55">
    <stop offset="0" stop-color="#5FD6FF" stop-opacity="0.45"/><stop offset="1" stop-color="#5FD6FF" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="tip" cx="0.35" cy="0.3" r="0.8">
    <stop offset="0" stop-color="#4A5FC8"/><stop offset="1" stop-color="#0B1034"/>
  </radialGradient>
</defs>
"""

def ring(cx, cy, r):
    return f"M{cx - r} {cy}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0Z"

def spikes():
    out = []
    for ang in (0, 45, 90, 135):
        out.append(
            f'<rect x="277" y="480" width="470" height="64" rx="32" fill="url(#spike)" '
            f'transform="rotate({ang} 512 512)"/>'
        )
    for ang in range(0, 360, 45):
        out.append(
            f'<circle cx="512" cy="280" r="31" fill="url(#tip)" '
            f'transform="rotate({ang} 512 512)"/>'
        )
    return "".join(out)

def composition(scale):
    s = scale
    return f"""
<g transform="translate(512 512) scale({s}) translate(-512 -512)">
  <!-- raised round plate: dark shadow bottom-right, light shadow top-left -->
  <circle cx="512" cy="512" r="352" fill="#120F45" opacity="0.65"
          transform="translate(32 34)" filter="url(#b30)"/>
  <circle cx="512" cy="512" r="352" fill="#FFFFFF" opacity="0.45"
          transform="translate(-28 -28)" filter="url(#b30)"/>
  <circle cx="512" cy="512" r="352" fill="url(#tile)"/>

  <!-- inset well with real inner shadows -->
  <circle cx="512" cy="512" r="272" fill="url(#well)"/>
  <g clip-path="url(#wellClip)">
    <path fill-rule="evenodd" fill="#7482B4" opacity="0.5" filter="url(#b18)"
          d="M0 0H1024V1024H0Z {ring(544, 544, 272)}"/>
    <path fill-rule="evenodd" fill="#FFFFFF" opacity="0.95" filter="url(#b18)"
          d="M0 0H1024V1024H0Z {ring(480, 480, 272)}"/>
  </g>

  <!-- the mine -->
  <ellipse cx="530" cy="552" rx="215" ry="215" fill="#0A0F2E" opacity="0.3" filter="url(#b16)"/>
  {spikes()}
  <circle cx="512" cy="512" r="168" fill="url(#ball)"/>
  <circle cx="512" cy="512" r="168" fill="url(#rim)"/>
  <ellipse cx="450" cy="445" rx="78" ry="42" fill="#FFFFFF" opacity="0.42"
           transform="rotate(-35 458 452)" filter="url(#b8)"/>
  <circle cx="512" cy="512" r="74" fill="#3D9BFF" opacity="0.9" filter="url(#b16)"/>
  <circle cx="512" cy="512" r="38" fill="url(#core)"/>
</g>"""

def svg(kind):
    bg_full = '<rect width="1024" height="1024" fill="url(#bg)"/><rect width="1024" height="1024" fill="url(#glow)"/>'
    bg_round = '<rect width="1024" height="1024" rx="224" fill="url(#bg)"/><rect width="1024" height="1024" rx="224" fill="url(#glow)"/>'
    if kind == "icon":
        body = bg_full + composition(0.9)
    elif kind == "win":
        body = bg_round + composition(0.88)
    elif kind == "bg":
        body = bg_full
    else:  # fg: keep everything inside the adaptive-icon safe zone
        body = composition(0.74)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" '
            f'viewBox="0 0 1024 1024">{DEFS}{body}</svg>')

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    files = {"icon": "icon.png", "win": "icon_win.png", "bg": "icon_bg.png", "fg": "icon_fg.png"}
    with sync_playwright() as p:
        browser = p.chromium.launch()
        page = browser.new_page(viewport={"width": 1024, "height": 1024})
        for kind, name in files.items():
            (OUT / f"icon_{kind}.svg").write_text(svg(kind))
            page.set_content(f'<body style="margin:0;background:transparent">{svg(kind)}</body>')
            page.screenshot(path=str(OUT / name), omit_background=True)
        browser.close()
    for kind in files:  # SVG sources are not needed in the app; keep PNGs only
        (OUT / f"icon_{kind}.svg").unlink()

if __name__ == "__main__":
    main()
