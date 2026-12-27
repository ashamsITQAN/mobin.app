import re,sys,json
src=open(sys.argv[1],encoding='utf-8').read().split('\n')
AR=re.compile(r'[\u0600-\u06FF]')
out=[];seen=set()
# JS/HTML string literals and text nodes containing Arabic
pat=re.compile(r'"((?:[^"\\\n]|\\.)*)"|\'((?:[^\'\\\n]|\\.)*)\'|`((?:[^`\\]|\\.)*)`|>([^<>]+)<')
for i,l in enumerate(src,1):
    l=re.sub(r'/\*.*?\*/','',l); l=re.sub(r'^\s*//.*$','',l); l=re.sub(r'<!--.*?-->','',l)
    for m in pat.finditer(l):
        s=next(g for g in m.groups() if g is not None)
        if not AR.search(s): continue
        s=re.sub(r'<[^>]+>','',s).strip()
        s=re.sub(r'\s+',' ',s)
        if len(s)<2 or not AR.search(s): continue
        key=s
        out.append((i,s))
print(len(out),len(set(s for _,s in out)),file=sys.stderr)
json.dump(out,open(sys.argv[2],'w'),ensure_ascii=False)
