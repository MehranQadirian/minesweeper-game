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
    <stop offset="0" stop-color="#93A6F5"/><stop offset="1" stop-color="#3A47AE"/>
  </linearGradient>
  <linearGradient id="tile" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#F0F3F9"/><stop offset="1" stop-color="#CFD6E4"/>
  </linearGradient>
  <linearGradient id="well" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#C2CADB"/><stop offset="1" stop-color="#DDE3EE"/>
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
  <clipPath id="wellClip"><circle cx="512" cy="512" r="225"/></clipPath>
</defs>
"""

def ring(cx, cy, r):
    return f"M{cx - r} {cy}a{r} {r} 0 1 0 {2 * r} 0a{r} {r} 0 1 0 {-2 * r} 0Z"

def spikes():
    bars = []
    for ang in (0, 45, 90, 135):
        bars.append(
            f'<rect x="338" y="490" width="348" height="44" rx="22" fill="url(#spike)" '
            f'transform="rotate({ang} 512 512)"/>'
        )
    return "".join(bars)

def composition(scale):
    s = scale
    return f"""
<g transform="translate(512 512) scale({s}) translate(-512 -512)">
  <!-- raised tile: dark shadow bottom-right, light shadow top-left -->
  <rect x="192" y="192" width="640" height="640" rx="170" fill="#151B4A" opacity="0.6"
        transform="translate(30 30)" filter="url(#b30)"/>
  <rect x="192" y="192" width="640" height="640" rx="170" fill="#FFFFFF" opacity="0.4"
        transform="translate(-26 -26)" filter="url(#b30)"/>
  <rect x="192" y="192" width="640" height="640" rx="170" fill="url(#tile)"/>

  <!-- inset well with real inner shadows -->
  <circle cx="512" cy="512" r="225" fill="url(#well)"/>
  <g clip-path="url(#wellClip)">
    <path fill-rule="evenodd" fill="#7F8BA6" opacity="0.75" filter="url(#b18)"
          d="M0 0H1024V1024H0Z {ring(540, 540, 225)}"/>
    <path fill-rule="evenodd" fill="#FFFFFF" opacity="0.9" filter="url(#b18)"
          d="M0 0H1024V1024H0Z {ring(484, 484, 225)}"/>
  </g>

  <!-- the mine -->
  <ellipse cx="528" cy="548" rx="150" ry="150" fill="#0A0F2E" opacity="0.35" filter="url(#b16)"/>
  {spikes()}
  <circle cx="512" cy="512" r="122" fill="url(#ball)"/>
  <ellipse cx="468" cy="462" rx="54" ry="32" fill="#FFFFFF" opacity="0.38"
           transform="rotate(-35 468 462)" filter="url(#b8)"/>
  <circle cx="512" cy="512" r="46" fill="#3D7BFF" opacity="0.85" filter="url(#b16)"/>
  <circle cx="512" cy="512" r="27" fill="url(#core)"/>

  <!-- flag -->
  <ellipse cx="694" cy="372" rx="30" ry="9" fill="#7F8BA6" opacity="0.55" filter="url(#b8)"/>
  <rect x="688" y="254" width="12" height="120" rx="6" fill="#26305F"/>
  <polygon points="700,256 774,288 700,322" fill="url(#flag)"/>
</g>"""

def svg(kind):
    bg_full = '<rect width="1024" height="1024" fill="url(#bg)"/>'
    bg_round = '<rect width="1024" height="1024" rx="224" fill="url(#bg)"/>'
    if kind == "icon":
        body = bg_full + composition(0.92)
    elif kind == "win":
        body = bg_round + composition(0.9)
    elif kind == "bg":
        body = bg_full
    else:  # fg: keep everything inside the adaptive-icon safe zone
        body = composition(0.72)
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
