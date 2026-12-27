// Screenshots of the published app for docs/native/screens (node capture.js [prefix]).
// Needs Playwright with Chromium. Stats, Quran Lab and Fanar requests are blocked so the shots stay stable.
const { chromium } = require('playwright');
const fs = require('fs'); fs.mkdirSync('screens', { recursive: true });
const T = (t) => `.modal.open [role=tab]:has-text("${t}")`;
const AY = [['mouse', '200,420']];   // a long press stands for a click on the ayah of page 1
const S = [
  ['01-main', []], ['02-main-dark', [['click', '#theme-go']]], ['03-find', [['click', '#find-open']]],
  ['04-index-surahs', [['click', '#bar-idx']]], ['05-index-juz', [['click', '#bar-idx'], ['click', T('الأجزاء')]]],
  ['06-index-hizb', [['click', '#bar-idx'], ['click', T('الأحزاب')]]],
  ['07-ayah-window', AY], ['08-surah-window', [['click', 'text=سورة الفاتحة >> nth=0']]],
  ['09-page-window', [['click', '[aria-label="الصفحة 1"]']]], ['10-listen-window', [...AY, ['click', '#sh-listen']]],
  ['11-hifz', [['click', '#hifz-open']]], ['12-hifz-guide', [['click', '#hifz-open'], ['click', '#hz-help']]],
  ['13-recite', [['click', '#ts-go']]], ['14-recite-guide', [['click', '#ts-go'], ['click', '#ts-help']]],
  ['15-report', [...AY, ['click', '#sh-report']]], ['16-share', [...AY, ['click', '#sh-share']]],
  ['40-welcome', [['click', '#set-open'], ['click', '#wl-open']]],
  ['42-ayah-mark', [['click', '[aria-label="علامة على الصفحة"]']]], ['50-wide-two-pages', []],
];
['عرض المصحف', 'المظهر والتلوين', 'التسميع والتلاوة', 'المحتوى', 'بياناتي', 'جديد التطبيق', 'تواصل معنا']
  .forEach((t, i) => S.push([`2${i}-settings-${i + 1}`, [['click', '#set-open'], ['click', T(t)]]]));
['نظرة عامة', 'الخطط والأهداف', 'الجلسات', 'الختمة', 'الحفظ', 'الإحصائيات', 'علاماتي', 'تعليقاتي']
  .forEach((t, i) => S.push([`3${i}-myspace-${i + 1}`, [['click', '#me-open'], ['click', T(t)]]]));
(async () => {
  const b = await chromium.launch(), only = process.argv[2];
  for (const [name, acts] of S) {
    if (only && !name.startsWith(only)) continue;
    const c = await b.newContext({ viewport: name.startsWith('50') ? { width: 1280, height: 800 } : { width: 390, height: 844 }, deviceScaleFactor: 2, locale: 'ar' });
    const p = await c.newPage(); await p.route(/mobin-stats|quranlab|cms\.itqan/, (r) => r.abort());
    await p.goto('https://mobin.app/', { waitUntil: 'networkidle', timeout: 60000 }).catch(() => {});
    await p.waitForTimeout(8000);   // the splash ends after 4.5 s
    for (const [k, v] of acts) {
      try {
        if (k === 'click') await p.click(v, { timeout: 5000 });
        else { const [x, y] = v.split(',').map(Number); await p.mouse.click(x, y); }
      } catch (e) { console.log(name, 'FAIL', v); }
      await p.waitForTimeout(1500);
    }
    await p.screenshot({ path: `screens/${name}.jpg`, type: 'jpeg', quality: 72 });
    await c.close();
  }
  await b.close();
})();
