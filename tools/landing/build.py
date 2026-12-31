"""Writes public/landing/index.html from page.html beside it: puts in the logo (from public/index.html) and the mushaf's line.

python3 tools/landing/build.py
"""
import os, re
here = os.path.dirname(os.path.abspath(__file__)); pub = os.path.join(here, "..", "..", "public")
read = lambda *p: open(os.path.join(*p), encoding="utf8").read()
logo = re.search(r'<symbol id="mobin-mark"[^>]*>(.*?)</symbol>', read(pub, "index.html"), re.S).group(1).replace("var(--accent)", "#0d6858").replace("var(--mark)", "#a17a22")
line = re.sub(r"^<\?xml[^>]*>\s*", "", read(here, "line.svg"))
# the sections of «تعرّف على مبين», from public/about.html (tools/article/build.js)
toc = re.search(r'<nav class="toc".*?</nav>', read(pub, "about.html"), re.S).group(0).replace('href="#', 'href="../about.html#')
open(os.path.join(pub, "landing", "index.html"), "w", encoding="utf8").write(read(here, "page.html").replace("@@LOGO@@", logo).replace("@@LINE@@", line).replace("@@TOC@@", toc))
