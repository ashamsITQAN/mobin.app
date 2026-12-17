# Report a mistake: no Fanar sign-in; the report goes to the worker that adds the API key (worker/fanar-report.js).
# Runs on the live site with this checkout's index.html in place of the deployed one. Prints what was posted and what the reader is told for each answer of Fanar.
import json, sys
from playwright.sync_api import sync_playwright
OUT = sys.argv[1] if len(sys.argv) > 1 else '/tmp'
posts = []; answer = {'status': 201, 'body': {'id': 1, 'created': True}}
def worker(route):
    r = route.request; h = {'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': '*', 'Access-Control-Allow-Methods': '*', 'Content-Type': 'application/json'}
    if r.method == 'OPTIONS': return route.fulfill(status=204, headers=h)
    posts.append(({k: v for k, v in r.headers.items() if k.startswith('x-') or k == 'accept-language'}, r.post_data_json))
    route.fulfill(status=answer['status'], headers=h, body=json.dumps(answer['body'], ensure_ascii=False))
with sync_playwright() as pw:
    b = pw.chromium.launch(executable_path='/opt/pw-browsers/chromium-1243/chrome-linux64/chrome')
    for vw in [(1200, 800), (390, 760)]:
        cx = b.new_context(viewport={'width': vw[0], 'height': vw[1]}, service_workers='block'); pg = cx.new_page(); errs = []
        pg.route(lambda u: u.split('#')[0].split('?')[0] in ('https://mobin.app/', 'https://mobin.app/index.html'), lambda r: r.fulfill(status=200, content_type='text/html; charset=utf-8', path='public/index.html'))
        pg.on('pageerror', lambda e: errs.append(str(e)))
        pg.route('**/mobin-fanar-report.a-shams.workers.dev/**', worker)
        pg.add_init_script("for (const [k,v] of [['apptour','1'],['welcome','1'],['news','999'],['closehint','1']]) localStorage.setItem('iqra-'+k, v)"); pg.goto('https://mobin.app/#p3'); pg.wait_for_selector('g.word')
        pg.evaluate("localStorage.setItem('iqra-touch','word')"); pg.reload(); pg.wait_for_selector('g.word'); pg.wait_for_timeout(6000)   # (the splash takes the first seconds)
        pg.locator('g.word[data-word-key="2:7:3"]').first.click(force=True); pg.wait_for_timeout(600)
        tabs = pg.locator('#tabs button'); names = tabs.all_inner_texts(); print(names)
        for i, n in enumerate(names):
            if tabs.nth(i).get_attribute('aria-disabled') == 'true': continue
            tabs.nth(i).click(); pg.wait_for_timeout(400)
            if pg.eval_on_selector('#sh-report', 'e=>e.hidden'): print(n, '-> no report'); continue
            pg.click('#sh-report'); pg.wait_for_timeout(300)
            print(n, '->', pg.inner_text('#rp-proj'), '|', pg.inner_text('#rp-where'), '| word box', not pg.eval_on_selector('#rp-word-box', 'e=>e.hidden'))
            if i == 0:
                pg.click('#rp-submit'); print('  empty:', pg.inner_text('#rp-msg'))
                pg.fill('#rp-text', 'في المعنى خطأ مطبعي'); pg.fill('#rp-email', 'bad@'); pg.click('#rp-submit'); print('  bad mail:', pg.inner_text('#rp-msg'))
                pg.fill('#rp-email', 'reader@example.com')
                pg.screenshot(path=f'{OUT}/report-{vw[0]}.png')
                for st, bd in [(429, {'error_name': 'throttled', 'message': 'x', 'extra': None}), (401, {'error_name': 'invalid_api_key', 'message': 'مفتاح غير صالح', 'extra': None}), (400, {'error_name': 'invalid_issue_context', 'message': 'الموضع غير مناسب', 'extra': None})]:
                    answer.update(status=st, body=bd); pg.click('#rp-submit'); pg.wait_for_timeout(300); print(' ', st, pg.inner_text('#rp-msg'))
                answer.update(status=200, body={'created': False}); pg.click('#rp-submit'); pg.wait_for_timeout(300); print('  resend toast:', pg.inner_text('#toast'))
                pg.click('#sh-report'); pg.wait_for_timeout(300); print('  mail kept:', pg.input_value('#rp-email'))
                pg.fill('#rp-text', 'خطأ آخر في الكلمة'); answer.update(status=201, body={'created': True}); pg.click('#rp-submit'); pg.wait_for_timeout(300); print('  toast:', pg.inner_text('#toast'), '| open', pg.eval_on_selector('#report', 'e=>e.classList.contains("open")'))
                print('  posted:', json.dumps(posts[-1], ensure_ascii=False))
            else:
                pg.fill('#rp-text', 'خطأ للتجربة هنا'); pg.click('#rp-submit'); pg.wait_for_timeout(300); print('  posted:', json.dumps(posts[-1][1]['context']), posts[-1][1]['asset_id'], 'mail' in json.dumps(posts[-1][1]))
                if pg.eval_on_selector('#report', 'e=>e.classList.contains("open")'): pg.click('#rp-close')
        print('errors', errs); cx.close()
    b.close()
