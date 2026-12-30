"""Summarize focused expression and condition terms from Questa 2021.1 -codeAll -details."""
from collections import Counter
from pathlib import Path
import csv,re,sys
path=Path(sys.argv[1])
raw=path.read_bytes()
text=raw.decode("utf-16" if raw.startswith((b'\xff\xfe',b'\xfe\xff')) else "utf-8-sig")
counts=Counter()
for block in text.split('=== Instance: /')[1:]:
    name,unit=block.splitlines()[:2]
    unit=unit.split('.')[-1]
    loc=re.search(r'g_row\[(\d)\]/g_col\[(\d)\]/u_router/g_in\[(\d)\]',name)
    group='shared or standalone'
    if loc:
        y,x,port=map(int,loc.groups())
        group='disconnected' if [y==4,x==3,y==0,x==0,False][port] else 'connected'
    for line,kind,hits,total in re.findall(r'Line +(\d+) Item [^\n]*\n(Condition|Expression) totals: (\d+) of (\d+)',block):
        counts[unit,int(line),kind,group]+=int(total)-int(hits)
if not counts: sys.exit('No focused rows found. Check the detailed report format.')
out=path.with_suffix('.lines.csv')
with out.open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['module','line','metric','input_subtree','missed_terms'])
    for key in sorted(counts): w.writerow([*key,counts[key]])
for k,v in sorted(counts.items()):
    if k[0]=='duato_vc_lane' and k[1] in (69,72) and k[3]=='connected': print(k,v)
print(out)
