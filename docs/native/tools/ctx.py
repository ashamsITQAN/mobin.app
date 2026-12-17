import re,sys,json
src=open(sys.argv[1],encoding='utf-8').read().split('\n')
data=json.load(open(sys.argv[2]))
ctx={};cur='head'
for i,l in enumerate(src,1):
    m=re.search(r'<(section|aside|div)[^>]*\bid="([^"]+)"[^>]*class="modal|<(section|aside)[^>]*\bid="([^"]+)"',l)
    if 1008<=i<=1497 and m: cur='شاشة #'+(m.group(2) or m.group(4))
    if i==1008: cur='شاشة #main (الصفحة الرئيسية)'
    f=re.match(r'\s*(?:async\s+)?function\s+(\w+)|\s*(?:const|let|var)\s+(\w+)\s*=\s*(?:async\s*)?(?:function|\()',l)
    if i>1497 and f: cur='دالة '+(f.group(1) or f.group(2))
    ctx[i]=cur
from collections import OrderedDict
g=OrderedDict()
for i,s in data:
    g.setdefault(ctx[i],[]).append((i,s))
w=open(sys.argv[3],'w',encoding='utf-8')
w.write('# كتالوج نصوص مبين الحرفية\n\nمستخرج آليًا من `public/index.html` (main 07dfb32) بالسكربت `docs/native/tools/strings.py`. كل نص بسطره في الملف، مجمّعًا حسب الشاشة (في الواجهة الثابتة) أو الدالة (فيما يبنيه الكود). النص هو المرجع الحرفي للنسخة الأصلية: يُنقل كما هو، و`${...}` موضع قيمة تُملأ وقت التشغيل.\n\n')
w.write(f'عدد النصوص: {len(data)} في {len(g)} موضعًا.\n\n')
for k,v in g.items():
    w.write(f'\n## {k}\n\n| السطر | النص |\n|---|---|\n')
    for i,s in v: w.write(f'| {i} | {s.replace("|","\\|")} |\n')
