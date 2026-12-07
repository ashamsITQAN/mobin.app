# The opening screen's line: line 7 of page 110 (5:15 «قد جاءكم من الله نور وكتاب مبين», Ahmad, 7 Dec 2026), taken at
# each build from the vector page as Fanar serves it, so a correction made there reaches it too. Nothing in the
# drawing is changed: the line's group and its ayah mark are copied out of the page whole, with the page's own
# transform, and only the ink colour becomes currentColor so the screen can colour it. The app crops it to its box.
# Usage: python3 scripts/splash_line.py public
import io, re, sys
pub = sys.argv[1] if len(sys.argv) > 1 else 'public'
PAGE, LINE, MARK = 110, 7, '5:15'
s = io.open(f'{pub}/pages/{PAGE:03d}.svg', encoding='utf8').read()

def group(start):
    """The whole <g …>…</g> element that opens at index start."""
    d, k = 0, start
    for m in re.finditer(r'<g\b[^>]*?(/?)>|</g>', s[start:]):
        if m.group(0) == '</g>': d -= 1
        elif not m.group(1): d += 1
        if d == 0: return s[start:start + m.end()]
    raise ValueError('unclosed group')

line = group(s.index(f'<g class="line" data-line="{LINE}"'))
mark = group(s.index(f'<g class="ayah-mark" id="mk-{MARK.replace(":", "-")}"'))
outer = re.search(r'<svg\b[^>]*>\s*(<g transform="[^"]*">)', s)
head = re.sub(r'\sid="[^"]*"', '', outer.group(0)[:outer.start(1) - outer.start(0)])
out = head + outer.group(1) + mark + line + '</g></svg>'
out = re.sub(r'fill="#231f20"', 'fill="currentColor"', out)
io.open(f'{pub}/splash-line.svg', 'w', encoding='utf8', newline='\n').write('<?xml version="1.0" encoding="UTF-8"?>\n' + out)
print('splash line', len(out), 'bytes;', len(re.findall(r'class="word"', line)), 'words')
