"""Check VC0 rank along every minimal 4x5 route in the routing model."""
from itertools import product
X,Y=4,5
nodes=list(product(range(X),range(Y)))
links=set()
pairs=set()
paths=0
def rank(edge):
    (x,y),(a,b)=edge
    if a!=x:
        return x if a>x else X-1-x
    return X-1+(y if b>y else Y-1-y)

def visit(u,d,possible):
    global paths
    if u==d:
        paths+=1
        return
    x,y=u
    a,b=d
    options=[]
    if x!=a: options.append((x+(1 if x<a else -1),y))
    if y!=b: options.append((x,y+(1 if y<b else -1)))
    # First direction is XY. Keep every previous possible VC0 edge even
    # across intervening adaptive hops, allowing any subset of XY hops on VC0.
    for v in options:
        edge=(u,v)
        if v==options[0]:
            links.add(edge)
            for old in possible:
                pairs.add((old,edge))
                if rank(old)>=rank(edge):
                    raise RuntimeError((old,edge))
            visit(v,d,possible+[edge])
        else:
            visit(v,d,possible)

for s,d in product(nodes,repeat=2):
    visit(s,d,[])
if len(links)!=62: raise RuntimeError('incomplete directed link set')
print('PASS route model: 400 ordered pairs including local,',paths,'minimal paths,',
      len(links),'directional VC0 links,',len(pairs),'ordered dependency pairs, all increasing')
