"""cap.py run.txt: strength, cap and what held the unit queues, at 5:00 and 7:00."""
import json,sys,collections
W='none full cap money kept both other'.split(); G=collections.defaultdict(list)
for l in open(sys.argv[1]):
    r=json.loads(l[2:]); d=dict(x.split('=') if '=' in x else (x,'') for x in r['arg'].split(','))
    G[d['p'],','.join(f'{k}={x}' for k,x in d.items() if k not in('p','human','map','seed')).replace('adapt_army_percent=','A')].append(r)
m=lambda v:sum(v)/max(len(v),1)
print('player variant at | n | foe army / me army = % | cap, army % of cap, matches with army >= 90 % of cap | bank | foe built/me | infantry tab: full, cap, money, kept, cap+money % | vehicle tab')
for k,R in sorted(G.items()):
    for i,at in((2,'5:00'),(4,'7:00')):
        S=[r['s'][i] for r in R if len(r['s'])>i]
        if not S: continue
        w=[sum(s[14][j]+(r2[14][j] if 0 else 0) for s in S for r2 in(s,)) for j in range(14)]
        q=['/'.join('%d'%round(100*h[x]/max(sum(h),1)) for x in(1,2,3,4,5)) for h in(w[:7],w[7:])]
        a,c,me=m([s[0] for s in S]),m([s[1] for s in S]),m([s[9] for s in S])
        print(*k,at,'|',len(S),f'| {a:.0f} / {me:.0f} = {100*a/max(me,1):.0f} | {c:.0f}, {100*a/c:.0f}, {sum(s[0]>=.9*s[1] for s in S)} | {m([s[2] for s in S]):.0f} | {m([s[7] for s in S]):.0f}/{m([s[12] for s in S]):.0f} | {q[0]} | {q[1]}')
