import json,re,sys,collections
G=collections.defaultdict(list); by=len(sys.argv)>2
for l in open(sys.argv[1]):
    r=json.loads(l[2:]); d=dict(x.split('=') if '=' in x else (x,'') for x in r['arg'].split(','))
    v=','.join(f"{k}={x}" for k,x in d.items() if k not in('p','human','map','seed')).replace('adapt_army_percent=','A')
    G[(d['p'],v)+((d['human'],) if by else ())].append(r)
m=lambda v:(lambda v:sum(v)/len(v) if v else -1)(list(v)); t=lambda x:'-' if x<=0 else '%d:%02d'%(x/900,x/15%60)
print('player,variant | W/L of n | len | me lost | foe built | foe lost | blds foe lost | @8:38 foe built,harv (n) | army%me at 4/5/6/7/8 | army at same | tk lost, minutes dry, frozen>4min at n, bank then, sold | hit | wave1')
for k,R in sorted(G.items()):
    L=[r for r in R if r['me830']>=0]; M=lambda x:m(r[x] for r in R)
    S=[[r['s'][i] for r in R if len(r['s'])>i] for i in range(1,6)]
    print(' '.join(k),'|',f"{sum(r['winner']==1 for r in R)}/{sum(r['winner']==2 for r in R)} of {len(R)} | {t(M('tick'))} ({t(min(r['tick'] for r in R))}-{t(max(r['tick'] for r in R))}) | {M('me_lost_units'):.0f} | {M('foe_built'):.0f} | {M('foe_lost_units'):.0f} | {M('foe_lost_buildings'):.1f} | {m(r['foebuilt'] for r in L):.0f},{m(r['foehar'] for r in L):.0f} ({len(L)}) |",
     '/'.join('%d'%(100*m(x[0] for x in s)/max(m(x[9] for x in s),1)) if s else '-' for s in S),'|','/'.join('%d'%m(x[0] for x in s) if s else '-' for s in S),
     f"| {M('tdead'):.1f}, {M('dry')/900:.1f}, {sum(r['dry']>3600 for r in R)}, {m(r.get('bankzero',-1) for r in R if r['zero']>0):.0f}, {M('sold') if 'sold' in R[0] else 0:.1f} | {t(m(r['hit'] for r in R if r['hit']))} | {t(m(r['wave1'] for r in R if r['wave1']))}")
