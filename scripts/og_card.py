# The site's share card (og:image, 1200x630) for WhatsApp and social media (Ahmad, 7 Dec 2026): the app's logo (docs/mockups/
# mobin-logo.svg, Ahmad's lettering, since 8 Dec 2026) in its light, the name, and the slogan as the vector line of page 110 that the opening screen shows (public/splash-line.svg,
# written by scripts/splash_line.py). Run where public/splash-line.svg exists and an Arabic system font is installed:
#   python scripts/og_card.py public      (needs: pip install resvg-py)
# Run it again if the drawing, the name or that line changes; the result is public/mobin-card.png.
import io, math, re, sys, resvg_py
pub = sys.argv[1] if len(sys.argv) > 1 else 'public'
W, H = 1200, 630
art = re.search(r'<svg[^>]*>(.*)</svg>', io.open('docs/mockups/mobin-logo.svg', encoding='utf8').read(), re.S).group(1)
line = io.open(f'{pub}/splash-line.svg', encoding='utf8').read()
inner = re.search(r'<svg\b[^>]*>(.*)</svg>', line, re.S).group(1).replace('currentColor', '#014a39')
LB = (30.12, 225.61, 302.67, 35.04)   # the line's own box in its page's units (measured in the browser)
cx, cy = 330, 300                       # the light's source: the logo's middle
rays = ''
for i in range(15):
    a = math.radians(-90 + (i - 7) * 12); w = math.radians(2.6 if i % 2 else 4.2); r = 520
    p = lambda t: (cx + math.cos(t) * r, cy + math.sin(t) * r)
    (x1, y1), (x2, y2) = p(a - w), p(a + w)
    rays += f'<path d="M{cx} {cy} L{x1:.0f} {y1:.0f} L{x2:.0f} {y2:.0f} Z" opacity="{.4 if i % 2 else .75}"/>'
lw = 560; lh = lw * LB[3] / LB[2]
T = round(cy - (lh + 168) / 2)          # the block (line, link, rule, phrase) centred on the logo's middle (Ahmad, 8 Dec 2026)
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">
<defs>
<radialGradient id="bg" cx="{cx/W}" cy="{cy/H}" r="1.1"><stop offset="0" stop-color="#fffaf0"/><stop offset=".35" stop-color="#f8e8cc"/><stop offset="1" stop-color="#e6caa0"/></radialGradient>
<radialGradient id="ray" cx="{cx}" cy="{cy}" r="520" gradientUnits="userSpaceOnUse"><stop offset="0" stop-color="#fff6d2"/><stop offset=".6" stop-color="#ffe6a0" stop-opacity=".5"/><stop offset="1" stop-color="#ffe6a0" stop-opacity="0"/></radialGradient>
<radialGradient id="glow"><stop offset="0" stop-color="#fffef6"/><stop offset=".4" stop-color="#fff0c2" stop-opacity=".8"/><stop offset="1" stop-color="#ffd98a" stop-opacity="0"/></radialGradient>
</defs>
<rect width="{W}" height="{H}" fill="url(#bg)"/>
<g fill="url(#ray)">{rays}</g>
<ellipse cx="{cx}" cy="{cy - 20}" rx="260" ry="170" fill="url(#glow)"/>
<g transform="translate({cx} {cy}) scale(.68) translate(-336 -358)">{art}</g>
<svg x="{890 - lw/2}" y="{T}" width="{lw}" height="{lh:.1f}" viewBox="{LB[0]} {LB[1]} {LB[2]} {LB[3]}" preserveAspectRatio="xMidYMid meet" overflow="visible">{inner}</svg>
<text x="890" y="{T + lh + 66:.0f}" font-family="Segoe UI" font-size="36" font-weight="600" letter-spacing="6" fill="#9a5a12" text-anchor="middle">mobin.app</text>
<rect x="{890 - 60}" y="{T + lh + 96:.0f}" width="120" height="3" rx="1.5" fill="#c99a4e"/>
<text x="890" y="{T + lh + 156:.0f}" font-family="Segoe UI" font-size="42" font-weight="600" fill="#014a39" text-anchor="middle" direction="rtl">تطبيق قرآن عصري وذكي</text>
</svg>'''
io.open(f'{pub}/mobin-card.png', 'wb').write(bytes(resvg_py.svg_to_bytes(svg_string=svg)))
io.open('docs/mockups/mobin-card.svg', 'w', encoding='utf8').write(svg)
print('card written')
