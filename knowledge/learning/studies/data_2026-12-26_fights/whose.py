"""python whose.py <ft.json>=<you_infolog> ... : was a round the PERSON's?  Their orders in the 25 s before it and during it, to ground units whose middle was within 1500 of it, against the ground units of ours there.
mine = the largest such order covers half of them or more; part = 15-50%; bot = less.  (fights.py's `ordered` counts any order that ends near the place, one scout is enough: wrong, 2026-12-26.)"""
import sys,json,re,collections as C
AIR=re.compile(r'^(corbw|corveng|corvamp|corape|corshad|corhurc|corfink|corawac|corca|coraca|corvalk)$'); NOF={'corcv','corck','corcom','cornecro','coracv','corack','cormlv'}
def cmds(p):
    o=[]
    for l in open(p,errors='replace'):
        if '[HCL] cmd' not in l: continue
        d=dict(re.findall(r'(\w+)=(\S+)',l))
        try: comp={a.split(':')[0]:int(a.split(':')[1]) for a in d['comp'].split(',')}; o.append((int(d['f']),float(d['cx']),float(d['cz']),comp,d['cmd']))
        except (KeyError,ValueError,IndexError): pass
    return o
if __name__=='__main__':
    for a in sys.argv[1:]:
        j,_,p=a.partition('='); H=cmds(p); D=json.load(open(j)); T=C.Counter(); mins=C.Counter(); last=0
        for g,F in D.items():
            dead=next((f['f0'] for f in F if f['f0']>9000 and f['en_army']*3<f['my_army']),10**9)
            for f in F:
                n=sum(v for k,v in f['my_comp'].items() if not AIR.match(k)); best=0
                for h in H:
                    if f['f0']-750<=h[0]<=f['f1'] and (h[1]-f['x'])**2+(h[2]-f['z'])**2<1500**2: best=max(best,sum(v for k,v in h[3].items() if not AIR.match(k) and k not in NOF))
                f['whose']='none there' if n==0 else 'mine' if best>=.5*n else 'part' if best>=.15*n else 'bot'
                if f['f0']<dead: T[f['whose']]+=1
                if '--show' in sys.argv or any(abs(f['f0']-m*30)<60 for m in (594,662,776)) and '22-26' in g: print('   %d:%02d'%(f['f0']//1800,f['f0']//30%60),f['whose'],'order to',best,'of',n,'ground units there; old flag',f['ordered'])
            gr=[h for h in H if any(not AIR.match(k) and k not in NOF for k in h[3])]; ar=[h for h in H if any(k in('corbw','corveng','corvamp','corape') for k in h[3])]
            print(g[-35:-22],'rounds while open:',dict(T),'| orders to ground units',len(gr),'air',len(ar),'| ground orders per 2 min',[sum(i*3600<=h[0]<(i+1)*3600 for h in gr) for i in range(1,9)])
        json.dump(D,open(j,'w'))
