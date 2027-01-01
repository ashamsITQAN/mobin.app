/* «تثبيت نسخة الويب» (Ahmad, 1 Jan 2027): the button that installs the site as an app, on a computer and on a phone. Shared by the
   app's page and the landing page: any element with data-install is such a button, and none shows where the site is already opened
   as an installed app. Chrome, Edge and their kin install at the press (beforeinstallprompt); Safari, Firefox and a browser that
   offers nothing have no such way, so the press shows the few steps of that browser. */
(() => {
  const root = document.documentElement, u = navigator.userAgent, APP = "(display-mode: standalone),(display-mode: minimal-ui),(display-mode: window-controls-overlay)";
  const css = document.createElement("style");
  css.textContent = `html.pwa-on [data-install]{display:none!important}
#pwa-how{box-sizing:border-box;width:min(440px,calc(100% - 24px));max-height:calc(100% - 24px);overflow:auto;margin:auto;padding:20px;border:1px solid var(--line,#cfd9d5);border-radius:16px;background:var(--panel,#fff);color:var(--ink,#1b2321);font:16px/1.75 var(--ui,"IBM Plex Sans Arabic","Segoe UI",Tahoma,sans-serif);text-align:start}
#pwa-how::backdrop{background:rgba(0,0,0,.45)}
#pwa-how h2{margin:0 0 6px;font-size:19px;line-height:1.5}#pwa-how p{margin:0 0 8px}
#pwa-how ol{margin:0 0 14px;padding-inline-start:24px}#pwa-how li{margin:8px 0}#pwa-how li::marker{font-weight:700;color:var(--accent,#0d6858)}
#pwa-how svg{width:22px;height:22px;vertical-align:-5px;margin-inline:3px;fill:none;stroke:var(--accent,#0d6858);stroke-width:1.9;stroke-linecap:round;stroke-linejoin:round}
#pwa-how button{display:block;width:100%;min-height:46px;border:0;border-radius:10px;background:var(--accent,#0d6858);color:var(--panel,#fff);font:inherit;font-weight:600;cursor:pointer}`;
  document.head.append(css);

  const mark = () => root.classList.toggle("pwa-on", navigator.standalone === true || matchMedia(APP).matches);
  mark(); matchMedia(APP).addEventListener("change", mark);

  let offer = null, waiting = null;
  addEventListener("beforeinstallprompt", (e) => { e.preventDefault(); offer = e; if (waiting) waiting(); });
  addEventListener("appinstalled", () => { offer = null; root.classList.add("pwa-on"); });

  const share = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 15V3.5M8 7l4-4 4 4M7.5 10.5H5.5v10h13v-10h-2"/></svg>', plus = '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="4" y="4" width="16" height="16" rx="4"/><path d="M12 8.5v7M8.5 12h7"/></svg>';
  function steps() {
    const ios = /iPhone|iPad|iPod/.test(u) || /Macintosh/.test(u) && navigator.maxTouchPoints > 0, android = /Android/.test(u);
    const inside = /FBAN|FBAV|Instagram|Twitter|Snapchat|; wv\)/.test(u) || ios && !/Safari\//.test(u);   // a page opened inside another app
    if (inside) return [`أنت تتصفح الموقع من داخل تطبيق آخر، والتثبيت يكون من المتصفح نفسه:`, [`افتح <b dir="ltr">mobin.app</b> في ${ios ? "سفاري" : "متصفح Chrome"}.`, `اضغط «تثبيت نسخة الويب» مرة أخرى.`]];
    if (ios) return ["", [`اضغط زر المشاركة ${share} في المتصفح. إن لم تره فاضغط زر النقاط الثلاث «…» أولًا.`, `مرّر القائمة واختر ${plus} «إضافة إلى الشاشة الرئيسية».`, `اضغط «إضافة»، فتظهر أيقونة مبين بين تطبيقاتك.`]];
    if (android) return ["", [`افتح قائمة المتصفح: النقاط الثلاث «⋮» أو الشُّرَط الثلاث «☰».`, `اختر «تثبيت» أو «إضافة إلى الشاشة الرئيسية».`, `وافق، فتظهر أيقونة مبين بين تطبيقاتك.`], "إن كنت ثبّتّها من قبل فستجدها بين تطبيقاتك."];
    if (/Firefox\//.test(u)) return ["", [`افتح <b dir="ltr">mobin.app</b> في متصفح Chrome أو Edge.`, `اضغط «تثبيت نسخة الويب».`], "متصفح فايرفوكس على الحاسوب لا يتيح للموقع أن يثبّت نفسه بزر."];
    if (/Macintosh/.test(u) && !/Chrom|Edg\//.test(u)) return ["", [`من شريط القوائم أعلى الشاشة اختر «ملف».`, `اختر «إضافة إلى Dock».`, `اضغط «إضافة»، فتظهر أيقونة مبين في Dock.`]];
    return ["", [`ابحث عن رمز التثبيت في طرف شريط العنوان أعلى المتصفح واضغطه.`, `إن لم تجده فافتح قائمة المتصفح، وابحث فيها عن «تثبيت الصفحة كتطبيق» أو «تثبيت هذا الموقع كتطبيق».`], "إن كنت ثبّتّها من قبل فستجدها بين برامج جهازك."];
  }
  function how() {
    let d = document.getElementById("pwa-how"); if (d) d.remove();
    const [lead, list, after] = steps(); d = document.createElement("dialog"); d.id = "pwa-how"; d.dir = "rtl"; d.setAttribute("aria-labelledby", "pwa-how-t");
    d.innerHTML = `<h2 id="pwa-how-t">تثبيت نسخة الويب</h2>${lead ? `<p>${lead}</p>` : ""}<ol>${list.map((x) => `<li>${x}</li>`).join("")}</ol>${after ? `<p>${after}</p>` : ""}<button type="button">حسنًا</button>`;
    d.addEventListener("click", (e) => { e.stopPropagation(); if (e.target === d || e.target.closest("button")) d.close(); });
    d.addEventListener("keydown", (e) => e.stopPropagation());   // the page's own keys (turning, closing a window) rest meanwhile
    d.addEventListener("close", () => d.remove());
    document.body.append(d); d.showModal();
  }
  let busy = false;
  document.addEventListener("click", async (e) => {
    if (busy || !e.target.closest || !e.target.closest("[data-install]")) return;
    busy = true;
    try {
      // pressed before the browser has looked at the page: a moment for its offer
      if (!offer && "onbeforeinstallprompt" in window) await new Promise((r) => { waiting = r; setTimeout(r, 1200); });
      waiting = null; const o = offer; offer = null;   // an offer serves once; the browser makes another if it is refused
      if (o) await o.prompt(); else how();
    } catch (x) { how(); } finally { busy = false; }
  });
})();
