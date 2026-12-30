import json,re
from playwright.sync_api import sync_playwright
NO="لا خلاف بين القراء في هذا الموضع"
def api(route):
    h={'Access-Control-Allow-Origin':'*','Content-Type':'application/json'}; m=re.search(r'/api/v1/word/word-qeraat/(\d+)/(\d+)/',route.request.url)
    if not m: return route.fulfill(status=404,headers=h,body='{}')
    s,a=map(int,m.groups()); route.fulfill(status=200,headers=h,body=json.dumps([{'sura_number':s,'aya_number':a,'word_number':i,'word':'x','content':("@ورش/قرأ بكذا.@الباقون/قرؤوا بكذا." if (a,i) in ((7,1),(7,10)) else NO)+"\n---{عند الوصل}---\n"+NO} for i in range(1,16)]))
with sync_playwright() as pw:
    b=pw.chromium.launch(executable_path='/usr/bin/google-chrome',args=['--no-sandbox'])
    pg=b.new_page(viewport={'width':1000,'height':820}); errs=[]; pg.on('pageerror',lambda e:errs.append(str(e)))
    pg.route('**/api.cms.itqan.dev/**',lambda r:r.fulfill(status=404,body='{}')); pg.route('**/dev.surahapp.com/**',api)
    pg.goto('http://localhost:8767/#p3'); pg.evaluate("localStorage.clear()"); pg.reload(); pg.wait_for_selector('g.word'); pg.wait_for_timeout(900)
    cnt=lambda: pg.evaluate("({gh:document.querySelectorAll('#spread g.word.gh').length,mt:document.querySelectorAll('#spread g.word.mt').length,qr:document.querySelectorAll('#spread g.word.qr').length,lines:document.querySelectorAll('.mtu,.qru').length,on:[...document.querySelectorAll('#wmark-card .wm-h input')].filter(b=>b.checked).map(b=>b.dataset.v)})")
    pg.click('#set-open'); print('default',cnt())
    pg.click('#set-tabs [data-v="look"]')
    for v in ['mut','qir','gharib','gharib']:   # each turns the one before it off; the last press turns gharib itself off
        pg.click(f'#wm-{v}'); pg.wait_for_timeout(1300); print(v,cnt())
    pg.click('#wm-qir'); pg.keyboard.press('Escape'); pg.wait_for_timeout(800)
    pg.locator('g.word[data-word-key="2:7:10"] .hit').first.click(force=True); pg.wait_for_timeout(700); print('qir on, tap word that is also a similar phrase →',pg.inner_text('#sh-big'),'|',pg.evaluate("[...document.querySelectorAll('#tabs button')].find(b=>b.classList.contains('on')||b.getAttribute('aria-selected')==='true')?.textContent"))
    pg.keyboard.press('Escape'); pg.reload(); pg.wait_for_selector('g.word'); pg.wait_for_timeout(1500); print('after reload',cnt()); print(errs); b.close()
