"""The clock's wrong calls, one by one (user 2026-12-26: "give me some examples of what it got wrong"), and whether who is ahead overall says more.  Reads paper.json."""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, io, contextlib
with contextlib.redirect_stdout(io.StringIO()): import paper_report as PR
W=PR.W; tm=PR.tm
L=[r for r in W if r[0]=='F']; rows=[]
sw=lambda o,e,a,b,x,y_:np.log((o+800*max(0,a-1.3*y_)+300)/(e+800*max(0,b-1.3*x)+300))
for r in L:
    o0,e0,o20,e20,sh,es,aa,ea=r[4:12]; me,he=r[12:19],r[19:26]; x,z,to,te=r[26:30]; won=me[5]<he[5]
    rows.append(dict(g=r[1],s=r[2],f=r[3],z=sw(o20,e20,sh,es,aa,ea),won=won,o0=o0,e0=e0,o20=o20,e20=e20,sh=sh,es=es,aa=aa,ea=ea,te20=he[1],tes=he[2],tea=he[4],lost=me[5],kill=he[5],x=x,z_=z,lead=to/max(1,te),fig=(me[3],he[3])))
y=np.array([q['won'] for q in rows],float); Z=np.array([q['z'] for q in rows]); g=np.array([q['g'] for q in rows]); ld=np.log(np.array([q['lead'] for q in rows])); fg=np.array([np.log((q['fig'][0]+2)/(q['fig'][1]+2)) for q in rows])
print('AUC arena rule %.3f | army of the whole map alone %.3f | rule + whole army %.3f | rule + fighters there %.3f'%(PR.auc(Z,y),PR.auc(ld,y),PR.auc(PR.cv([Z,ld],y,g),y),PR.auc(PR.cv([Z,fg],y,g),y)))
for nm,k in(('whole army under 0.8x',ld<np.log(.8)),('0.8-1.25x',abs(ld)<=np.log(1.25)),('over 1.25x',ld>np.log(1.25))): print('  %-22s AUC of the rule %.2f, won %d%% of %d | rule says behind but won: %d of %d'%(nm,PR.auc(Z[k],y[k]),100*y[k].mean(),k.sum(),(k&(Z<np.log(.8))&(y==1)).sum(),(k&(Z<np.log(.8))).sum()))
def show(q): print('  %-7s s%d %5s at %5d,%5d | rule %.2f | ours in 20 s %5d, theirs believed %5d true %5d | Shurikens near %d v %d (true %d), AA ours %d, theirs believed %d true %d | figs near %d v %d | we lost %4d killed %4d metal | whole army %.2fx'%(q['g'],q['s'],tm(q['f']),q['x'],q['z_'],np.exp(q['z']),q['o20'],q['e20'],q['te20'],q['sh'],q['es'],q['tes'],q['aa'],q['ea'],q['tea'],*q['fig'],q['lost'],q['kill'],q['lead']))
big=[q for q in rows if q['s']==0 and q['lost']+q['kill']>=900]
print('side 0, said well ahead, lost'); [show(q) for q in sorted([q for q in big if not q['won']],key=lambda q:-q['z'])[:9]]
print('side 0, said well behind, won'); [show(q) for q in sorted([q for q in big if q['won']],key=lambda q:q['z'])[:9]]
V=[r for r in W if r[0]=='V' and r[2]==0]
print('RAIDS side 0: pick that was truly shut or poor, against where they went')
for r in sorted(V,key=lambda r:r[8][1][0]/r[5]-r[8][0][0]/r[5])[:9]: pk=r[10]; print('  %-7s %5s %5d metal from %s | clock: x,z,eco,open,way,Shurikens needed,ground shuts after %s; TRUE open %d s, eco %d | went %s: true open %d s, eco %d; killed %d, lost %d%% | army %.2fx, Shurikens %d'%(r[1],tm(r[3]),r[5],pk['at'],pk['score'],r[8][1][1],r[8][1][2],pk['went'],r[8][0][1],r[8][0][2],r[6],100*r[11],r[12],pk['ns']))
print('RAIDS side 0: places it named that were truly open and rich, and where they went')
for r in sorted([r for r in V if r[8][1][1]>=20],key=lambda r:-(r[8][1][0]-r[8][0][0])/r[5])[:9]: pk=r[10]; print('  %-7s %5s %5d metal from %s | clock %s; TRUE open %d s, eco %d | went %s: open %d s, eco %d; killed %d, lost %d%% | army %.2fx'%(r[1],tm(r[3]),r[5],pk['at'],pk['score'],r[8][1][1],r[8][1][2],pk['went'],r[8][0][1],r[8][0][2],r[6],100*r[11],r[12]))
A=[r for r in W if r[0]=='V']; m=np.array([r[5] for r in A]); kv=np.array([r[6] for r in A]); a=np.array([r[12] for r in A]); op=np.array([r[8][0][1] for r in A]); ls=np.array([r[11] for r in A])
print('RAIDS both sides by whole-army lead')
for lo,hi in((0,.8),(.8,1.25),(1.25,2),(2,99)):
    k=(a>=lo)&(a<hi); print('  lead %.2f-%.2f: n %d | killed per metal sent %.2f | lost %d%% | truly open under 12 s: n %d, killed per metal %.2f'%(lo,hi,k.sum(),kv[k].sum()/m[k].sum(),100*ls[k].mean(),(k&(op<12)).sum(),kv[k&(op<12)].sum()/max(1,m[k&(op<12)].sum())))
