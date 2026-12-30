"""Optional. Python 3, no dependencies. Summarize a Questa -codeAll report."""
import sys, re, collections, csv, pathlib
path=pathlib.Path(sys.argv[1])
raw=path.read_bytes()
s=raw.decode('utf-16' if raw.startswith((b'\xff\xfe',b'\xfe\xff')) else 'utf-8-sig')
D=collections.defaultdict(lambda:collections.defaultdict(complex))
states=collections.Counter()
gaps=[]
for b in s.split('=== Instance: /')[1:]:
 name=b.splitlines()[0];unit=b.splitlines()[1].split('.')[-1]
 m=re.search(r'g_row\[(\d)\]/g_col\[(\d)\]/u_router/g_in\[(\d)\]',name)
 edge=m and int(m[3]) in [0 if m[1]=='4' else -1,1 if m[2]=='3' else -1,2 if m[1]=='0' else -1,3 if m[2]=='0' else -1]
 for k,n,h in re.findall(r'^    ([A-Za-z ]+?) +(\d+) +(\d+) +\d+ +[0-9.]+%',b,re.M):
  for x in ['all','boundary' if edge else 'other',unit,name.split('/')[0]]:
   D[x][k]+=complex(int(h),int(n))
  if k=='FSM Transitions' and m and not edge and int(h)<int(n):
   gaps.append((name,h,n,int(n)-int(h)))
  if k=='FSM States' and m and not edge and m[3]!='4' and h==n:
   states[(name.split('/')[0],int(re.search(r'g_vc\[(\d)\]',name)[1]))]+=1
if not D: sys.exit('No by-instance rows found')
out=path.with_suffix('.metrics.csv')
with out.open('w',newline='') as f:
 w=csv.writer(f);w.writerow(['scope','metric','hits','total','missed','percent'])
 for group,metrics in D.items():
  for k,v in metrics.items():
   w.writerow([group,k,int(v.real),int(v.imag),int(v.imag-v.real),round(100*v.real/v.imag,2) if v.imag else 'NA'])
print('Directional input lanes visiting all four states, out of 62 each')
for tb in ['tb_mesh_cov','tb_smoke']:
 print(tb,[states[tb,i] for i in range(4)])
print('Overlapping groups, do not add across scopes. See',out)
print(*[line for line in s.splitlines() if 'Total Coverage By Instance' in line])

with path.with_suffix('.fsm_gaps.csv').open('w',newline='') as f:
 w=csv.writer(f); w.writerow(['connected_instance','hits','bins','misses']); w.writerows(gaps)
print('Connected FSM transition misses',sum(row[3] for row in gaps))
