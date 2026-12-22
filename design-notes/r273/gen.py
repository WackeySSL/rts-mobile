F='file:///home/user/rts-mobile/assets/art/fonts/'
D='file:///tmp/claude-0/s/669082184132/scratchpad/r273/'
CSS=f'''
@font-face{{font-family:Inter;src:url({F}inter/Inter-Regular.ttf);font-weight:400}}
@font-face{{font-family:Inter;src:url({F}inter/Inter-Bold.ttf);font-weight:700}}
@font-face{{font-family:Plex;src:url({F}ibm-plex-mono/IBMPlexMono-Regular.ttf)}}
@font-face{{font-family:Rob;src:url({F}roboto-condensed/RobotoCondensed-Bold.ttf);font-weight:700}}
*{{box-sizing:border-box;margin:0;padding:0}}
body{{font-family:Inter;color:#E9ECE7;background:#0b1013;line-height:1.15}}
.caps{{font-family:Rob;font-weight:700;letter-spacing:.09em;text-transform:uppercase}}
.num{{font-family:Plex}}
.am{{color:#F4B653}} .dim{{color:#94A6AB}} .mute{{color:#5C727B}} .ok{{color:#AFC58D}}
.card{{position:absolute;background:#111A20;border:1px solid #33434A;border-radius:7px;padding:7px}}
.btns{{display:flex;gap:2px}} .btn{{flex:1;height:48px;background:#12161E;border:1px solid #33434A;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:14px;letter-spacing:.12em}}
.tab{{display:grid;grid-template-columns:1fr auto auto;column-gap:12px;row-gap:5px;font-size:16.5px;align-items:center}}
.tab .num{{font-size:19px;text-align:right}} .tab .h{{text-align:right}} .tab span{{white-space:nowrap}}
.bar{{height:12px;background:#33434A;position:relative;flex:1}} .bar i{{position:absolute;left:0;top:0;bottom:0;background:#F4B653}}
.badge{{position:relative;flex:none;background:#0C1216;border:1.5px solid #33434A;border-radius:6px;display:flex;align-items:center;justify-content:center}}
.badge.on{{border-color:#F4B653;background:#2a2318}}
.lbl{{position:absolute;font-size:15px;font-weight:700;color:#fff;background:#2b5fb0;padding:4px 10px;border-radius:4px}}
svg{{display:block}}
'''
def chev(n,s,col,sw=3):
    step=s/max(n+1,4); base=(s+step*n)/2; o=''
    for i in range(n):
        t=base-step*(i+1); o+=f'<polyline points="1,{t+step*.7:.1f} {s/2},{t:.1f} {s-1},{t+step*.7:.1f}" fill="none" stroke="{col}" stroke-width="{sw}"/>'
    return f'<svg width="{s}" height="{s}" viewBox="0 0 {s} {s}" style="overflow:visible">{o}</svg>'
def badge(n,box=40,on=True,cur=False,dim=False):
    c='#F4B653' if on else '#5C727B'
    s=box*.6
    return f'<div class="badge {"on" if cur else ""}" style="width:{box}px;height:{box}px">{chev(n,s,c,2.6 if box>=40 else 2)}</div>'
def lock(s,col,open_=False):
    sh='M40 58 V40 A24 24 0 0 1 88 40 V58' if not open_ else 'M40 58 V36 A24 24 0 0 1 86 26'
    return f'<svg width="{s}" height="{s}" viewBox="0 0 128 128" style="flex:none"><path d="{sh}" fill="none" stroke="{col}" stroke-width="14"/><rect x="18" y="56" width="92" height="64" rx="12" fill="{col}"/></svg>'
STAR='<svg width="52" height="52" viewBox="0 0 128 128"><polygon points="64,10 77,46 116,48 86,73 96,112 64,90 32,112 42,73 12,48 51,46" fill="#30A46C" stroke="#0F3B27" stroke-width="4"/><polygon points="64,64 86,73 96,112 64,90" fill="#247B51"/><polygon points="64,64 116,48 86,73" fill="#247B51"/></svg>'
HEAD=f'<div style="display:flex;align-items:center;gap:8px;height:56px;padding-left:4px">{STAR}<div class="caps" style="font-size:36px">Victory</div></div>'
def table(time=False):
    r=[('Units built',91,55),('Units lost',60,51),('Buildings lost',0,7),('Credits harvested','63500','15300')]
    t='<div class="tab"><span></span><span class="h">You</span><span class="h">Enemy</span>'
    if time: t='<div class="num" style="font-size:19px;margin-bottom:8px">Match time 19:23</div>'+t
    for a,b,c in r: t+=f'<span>{a}</span><span class="num">{b}</span><span class="num">{c}</span>'
    return t+'</div>'
BT='<div class="btns"><div class="btn">PLAY AGAIN</div><div class="btn">BACK</div></div>'
def gain(up,xp): 
    return f'<div class="caps" style="font-size:25px;white-space:nowrap;letter-spacing:.07em">{"<span class=am>Rank up!</span> " if up else ""}+{xp} XP</div>'
def A(up,xp,have,need,rank,name):
    return f'''{gain(up,xp)}<div style="display:flex;gap:9px;margin-top:5px;align-items:center">{badge(rank,46,cur=True)}
<div style="flex:1"><div class="caps am" style="font-size:18px">Rank {rank} &nbsp;{name}</div><div class="bar" style="margin:4px 0 3px"><i style="width:{100*have/need}%"></i></div><div class="num" style="font-size:15px">{have} / {need} XP</div></div></div>'''
def B(up,xp,have,need,rank,name,nxt,line):
    return f'''{gain(up,xp)}<div style="display:flex;gap:7px;margin-top:6px;align-items:center">{badge(rank,42,cur=True)}
<div style="flex:1;text-align:center"><div class="num" style="font-size:15px;margin-bottom:3px">{have} / {need} XP</div><div class="bar"><i style="width:{100*have/need}%"></i></div></div>{badge(rank+1,42,on=False)}</div>
<div class="caps" style="display:flex;justify-content:space-between;font-size:14px;margin-top:3px;letter-spacing:.07em"><span class="am">{name}</span><span class="dim">{nxt}</span></div>
<div style="display:flex;gap:6px;align-items:center;font-size:14.5px;margin-top:6px;white-space:nowrap">{line}</div>'''
OPEN=lock(16,'#AFC58D',True)+'<span class="ok">New map open: River Valley</span>'
NEXT=lock(16,'#94A6AB')+'<span class="dim">30 XP to go: Hard opponent</span>'
def land(inner,time):
    left=HEAD+('' if time else '<div class="num" style="font-size:19px;margin:2px 0 4px">Match time 19:23</div>')+inner
    return f'<div class="card" style="left:172px;top:66px;width:571px"><div style="display:flex;gap:26px;margin-bottom:10px;min-height:206px"><div style="width:246px">{left}</div><div style="flex:1;padding-top:6px">{table(time)}</div></div>{BT}</div>'
def port(inner):
    return f'<div style="position:absolute;left:40px;top:225px;width:332px;height:440px;background:#131b21"></div><div class="card" style="left:58px;top:236px;width:296px">{HEAD}<div class="num" style="font-size:19px;margin:2px 0 4px">Match time 19:23</div>{inner}<div style="margin:12px 0 10px">{table()}</div>{BT}</div>'
def page(name,w,h,body): open(name+'.html','w').write(f'<html><head><meta charset=utf8><style>{CSS} body{{width:{w}px;height:{h}px;position:relative;overflow:hidden}}</style></head><body>{body}</body></html>')
def bg(n,w,h): return f'<img src="{D}now-{n}.png" style="position:absolute;left:0;top:0;width:{w}px;height:{h}px">'
def crop(inner,w,h,x,y): return f'<div style="position:relative;width:{w}px;height:{h}px;overflow:hidden"><div style="position:absolute;left:{-x}px;top:{-y}px;width:915px;height:412px">{inner}</div></div>'
bl=bg('result-review_phone',915,412)
cells=[('NU',bl),('A  Tydelig bjælke',bl+land(A(True,110,10,150,2,'Scout'),False)),
 ('B  Fra rang til rang (rang op)',bl+land(B(True,110,10,150,2,'Scout','Lancer',OPEN),True)),
 ('B  Næste kamp (ingen rang op)',bl+land(B(False,110,120,150,2,'Scout','Lancer',NEXT),True))]
g='<div style="display:grid;grid-template-columns:605px 605px;gap:14px;padding:14px">'
for t,c in cells: g+=f'<div><div style="font-size:19px;font-weight:700;padding:2px 0 8px">{t}</div>{crop(c,605,306,155,50)}</div>'
page('card',1252,702,g+'</div>')
bp=bg('result-review_phone_portrait',412,915)
g='<div style="display:flex;gap:14px;padding:14px">'
for t,c in [('NU',bp),('A',bp+port(A(True,110,10,150,2,'Scout'))),('B',bp+port(B(True,110,10,150,2,'Scout','Lancer',OPEN)))]:
    g+=f'<div><div style="font-size:19px;font-weight:700;padding:2px 0 8px">{t}</div><div style="position:relative;width:310px;height:458px;overflow:hidden"><div style="position:absolute;left:-51px;top:-218px;width:412px;height:915px">{c}</div></div></div>'
CARDP=g
# rank screen
RK=[(1,'Recruit','',0),(2,'Scout','River Valley',100),(3,'Lancer','Hard opponent',250),(4,'Warden','High Ground',500),(5,'Marshal','',900),(6,'Strategist','',1400),(7,'Commander','',2000)]
def cell(r,t,u,x,cw):
    cur=r==2; on=r<=2; b=58 if cur else 46
    c="ok" if on else "dim"
    lk=f'<div style="display:flex;gap:3px;align-items:center;justify-content:center;font-size:12px;margin-top:4px;white-space:nowrap" class="{c}">{lock(12,"#AFC58D" if on else "#94A6AB",on)}{u}</div>' if u else ''
    return f'<div style="width:{cw}px;text-align:center;flex:none"><div style="height:62px;display:flex;align-items:center;justify-content:center">{badge(r,b,on=on,cur=cur)}</div><div class="caps {"am" if on else "dim"}" style="font-size:13.5px;margin-top:4px;letter-spacing:.05em">{t}</div>{lk}</div>'
def ladder():
    cw=100; w=886; ex=w-7*cw
    o=f'<div style="position:relative;height:112px;width:{w}px;margin-top:4px">'
    def ln(x,l,c,h=6): return f'<div style="position:absolute;left:{x}px;top:{31-h/2}px;width:{l}px;height:{h}px;background:{c}"></div>'
    o+=ln(cw/2,cw,'#F4B653'); bx=cw*1.5+29; bl_=cw+ex-29-23
    o+=ln(cw*2.5+ex,cw*4,'#33434A')
    o+=ln(bx,bl_,'#33434A',14)+ln(bx,bl_*10/150,'#F4B653',14)
    o+=f'<div class="num" style="position:absolute;left:{bx}px;width:{bl_}px;top:1px;text-align:center;font-size:17px">10 / 150 XP</div>'
    o+=f'<div class="dim" style="position:absolute;left:{bx+20}px;width:{bl_-40}px;top:44px;text-align:center;font-size:13.5px">140 XP to Lancer</div>'
    o+='<div style="position:absolute;left:0;top:0;display:flex">'
    for i,k in enumerate(RK):
        o+=cell(*k,cw)
        if i==1: o+=f'<div style="width:{ex}px"></div>'
    return o+'</div></div>'
EARN=[('Win','+100'),('Draw','+60'),('Defeat','+40'),('Each minute','+4'),('Easy','x 0.7'),('Hard','x 1.4')]
def earn(cols):
    r=[('Win','100'),('Draw','60'),('Defeat','40'),('Each minute','+4'),('Mission won','120'),('Lesson','40')]
    o=f'<div style="border:1px solid #33434A;border-radius:8px;background:#11171C;padding:9px 12px;margin-top:12px"><div class="num am" style="font-size:13px;letter-spacing:.08em;margin-bottom:6px">HOW YOU EARN XP</div><div style="display:grid;grid-template-columns:repeat({cols},auto);justify-content:space-between;row-gap:5px;column-gap:14px;font-size:15px">'
    for a,c in r: o+=f'<span>{a} <span class="num am">{c}</span></span>'
    return o+'</div><div class="dim" style="font-size:13px;margin-top:6px">Time counts for 10 minutes. Easy pays 70 % for the result, Hard 140 %.</div></div>'
def rankL():
    b=bg('rank-review_phone',915,412)
    b+='<div style="position:absolute;left:0;top:118px;width:915px;height:294px;background:#1D2129"></div><div style="position:absolute;left:12px;top:126px;width:886px">'
    b+='<div class="caps am" style="font-size:22px;margin-bottom:8px">Rank 2 &nbsp;Scout</div>'+ladder()+earn(6)
    return b+'</div>'
def rankP():
    b=bg('rank-review_phone_portrait',412,915)
    b+='<div style="position:absolute;left:0;top:TOPpx;width:412px;height:700px;background:#1D2129"></div><div style="position:absolute;left:12px;top:TOPpx;width:388px">'
    b+='<div class="caps am" style="font-size:22px;margin-bottom:10px">Rank 2 &nbsp;Scout</div>'
    for r,t,u,x in RK:
        cur=r==2; on=r<=2
        rt=f'<div style="display:flex;gap:4px;align-items:center;font-size:14px" class="{"ok" if on else "dim"}">{lock(14,"#AFC58D" if on else "#94A6AB",on)}{u}</div>' if u else ''
        mid=f'<div class="caps {"am" if on else "dim"}" style="font-size:16px;letter-spacing:.07em">{t}</div>'
        if cur: mid=f'<div style="display:flex;justify-content:space-between">{mid}{rt}</div><div class="bar" style="margin:6px 0 5px"><i style="width:{1000/150}%"></i></div><div style="display:flex;justify-content:space-between;font-size:14px"><span class="num">10 / 150 XP</span><span class="dim">140 XP to Lancer</span></div>'; rt=''
        b+=f'<div style="display:flex;align-items:center;gap:12px;height:{84 if cur else 52}px;position:relative">'
        if r<7: b+=f'<div style="position:absolute;left:28px;top:{42 if cur else 26}px;width:4px;height:{68 if cur or r==1 else 52}px;background:{"#F4B653" if r==1 else "#33434A"}"></div>'
        b+=f'<div style="width:60px;display:flex;justify-content:center;position:relative">{badge(r,58 if cur else 42,on=on,cur=cur)}</div><div style="flex:1">{mid}</div>{rt}</div>'
    return b+earn(2)+'</div>'
g='<div style="padding:14px;display:grid;gap:14px">'
for t,c in [('NU',bg('rank-review_phone',915,412)),('NY  Rangstigen',rankL())]: g+=f'<div><div style="font-size:19px;font-weight:700;padding:2px 0 8px">{t}</div><div style="position:relative;width:915px;height:412px;overflow:hidden;border:1px solid #33434A">{c}</div></div>'
page('rank',945,926,g+'</div>')
g=CARDP+'</div><div style="display:flex;gap:14px;padding:0 14px 14px">'
for t,c in [('NU',bg('rank-review_phone_portrait',412,915)),('NY  Rangstigen',rankP().replace('TOP','122'))]: g+=f'<div><div style="font-size:19px;font-weight:700;padding:2px 0 8px">{t}</div><div style="position:relative;width:412px;height:740px;overflow:hidden;border:1px solid #33434A">{c}</div></div>'
page('upright',986,1296,g+'</div>')
