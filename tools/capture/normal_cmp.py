"""TEMPORARY: normal_cmp.py A.txt B.txt: every cell of A, and A minus B for the cells both have, paired by match."""
import sys
import json,collections,random
random.seed(1)
def load(f):
    G=collections.defaultdict(dict)
    for l in open(f):
        r=json.loads(l[2:]); d=dict(x.split('=') if '=' in x else (x,'') for x in r['arg'].split(','))
        v=','.join(f'{k}={x}' for k,x in d.items() if k not in('p','human','map','seed')).replace('adapt_army_percent=','A').replace(',adapt_counter_percent=0,raid_recovery=0','old').replace(',tk=3900,rk=1',' raid'); G[d['p'],v][d['human'],d['map'],d['seed']]=r
    return G
m=lambda v:sum(v)/len(v) if v else float('nan'); t=lambda x:'%d:%02d'%(x/900,x/15%60) if x==x else '-'
def ci(D): B=sorted(sum(random.choices(D,k=len(D)))/len(D) for _ in range(3000)); return f'{m(D):+.1f} ({B[75]:+.1f} to {B[2924]:+.1f})'
def row(R):
    X=list(R.values()); s=lambda i,j:m([r['s'][i][j] for r in X if len(r['s'])>i]); w=lambda i,j:m([r['w'][i][j] for r in X if len(r.get('w',[]))>i])
    return f"n{len(X)} {sum(r['winner']==1 for r in X)}/{sum(r['winner']==2 for r in X)}/{sum(r['winner']==0 for r in X)} {t(m([r['tick'] for r in X]))} lost {m([r['me_lost_units'] for r in X]):.0f} built {m([r['foe_built'] for r in X]):.0f} frozen {sum(r['dry']>3600 for r in X)} 5:00 {s(2,0):.0f}/{s(2,9):.0f} 7:00 {s(4,0):.0f}/{s(4,9):.0f} w1 {t(w(0,0))} {w(0,1):.0f} w2 {t(w(1,0))} {w(1,1):.0f}"
def d(A,B): K=[k for k in A if k in B]; return 'min '+ci([(A[k]['tick']-B[k]['tick'])/900 for k in K])+' lost '+ci([A[k]['me_lost_units']-B[k]['me_lost_units'] for k in K])
A=load(sys.argv[1]); B=load(sys.argv[2]) if len(sys.argv)>2 else {}
for k in sorted(A):
    print(*k,'|',row(A[k]))
    if k in B: print('    A - B:',d(A[k],B[k]))
