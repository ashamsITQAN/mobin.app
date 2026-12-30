from playwright.sync_api import sync_playwright
from PIL import Image
with sync_playwright() as pw:
    b=pw.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
    cx=b.new_context(viewport={'width':390,'height':800},device_scale_factor=3,is_mobile=True,has_touch=True); pg=cx.new_page(); errs=[]; pg.on('pageerror',lambda e:errs.append(e.stack[:300]))
    pg.goto('http://localhost:8767/#p3'); pg.wait_for_selector('g.word .hit'); pg.wait_for_timeout(500)
    pg.click('#set-open'); pg.wait_for_timeout(300); pg.click('#set-tabs [data-v="look"]'); pg.wait_for_timeout(200)
    print('wmark before',pg.evaluate("localStorage.getItem('iqra-wmark')"))
    pg.check('#set-ruku'); pg.wait_for_timeout(500); print('toast:',pg.inner_text('#toast')); print('wmark after',repr(pg.evaluate("localStorage.getItem('iqra-wmark')")))
    pg.screenshot(path='/home/claude/tools/ruku-set.png')
    pg.keyboard.press('Escape'); pg.wait_for_timeout(4500)
    print('p3 marks',pg.evaluate("[...document.querySelectorAll('.art svg text.ruku')].map(t=>t.querySelector('title').textContent)"))
    pg.screenshot(path='/home/claude/tools/ruku-p3.png')
    for p in (4,2,604,50):
        pg.evaluate(f"location.hash='#p{p}'"); pg.wait_for_timeout(1200); print(p,pg.evaluate("document.querySelectorAll('.art svg text.ruku').length"))
    pg.screenshot(path='/home/claude/tools/ruku-p50.png')
    # flow view
    pg.evaluate("localStorage.setItem('iqra-view','flow');location.hash='#p4'"); pg.reload(); pg.wait_for_selector('g.word .hit'); pg.wait_for_timeout(1200); print('flow',pg.evaluate("document.querySelectorAll('.art svg text.ruku').length")); pg.screenshot(path='/home/claude/tools/ruku-flow.png')
    pg.evaluate("localStorage.setItem('iqra-view','print')"); pg.reload(); pg.wait_for_selector('g.word .hit'); pg.wait_for_timeout(600)
    pg.click('#set-open'); pg.wait_for_timeout(300); pg.click('#set-tabs [data-v="look"]'); pg.click('#wm-mut'); pg.wait_for_timeout(400)
    print('choose mut -> ruku',pg.evaluate("localStorage.getItem('iqra-ruku')"),pg.is_checked('#set-ruku'),pg.evaluate("document.querySelectorAll('.art svg text.ruku').length"),errs)
    b.close()
ims=[Image.open(f'/home/claude/tools/{n}.png') for n in ('ruku-p3','ruku-p50','ruku-flow','ruku-set')]
o=Image.new('RGB',(sum(i.width for i in ims),ims[0].height),'white'); x=0
for i in ims: o.paste(i,(x,0)); x+=i.width
o.resize((o.width//3,o.height//3)).save('/home/claude/tools/ruku-real.png')
