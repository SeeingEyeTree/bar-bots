import re,sys,os,collections as C
for t in sys.argv[1:]:
    B=C.Counter();by=C.Counter();seen=set()
    for l in open(os.environ['TEMP']+'/'+t+'.log',errors='replace'):
        if '<T1>' in l: continue
        m=re.search(r'\[STATS\] destroyed frame=(\d+) team=(\d) def=(\w+) mv=\d+ attacker_team=(\S+) attacker_def=(\w+)',l)
        if not m or m[4] not in '01' or m[4]==m[2]: continue
        k=(m[1],m[2],m[3]); 
        f=int(m[1]);d=m[3]
        con=d in('corck','corcv','corca','coracv','corack','coraca'); bld=d in('cormex','corwin','cornanotc','corsolar','corllt','corlab','corvp','corap','corrad')
        if con or bld:
            for lim in (5,8,11):
                if f<=lim*1800: B[m[4],'con' if con else 'bld',lim]+=1
            if m[4]=='0' and f<=8*1800: by[d+'<'+m[5]]+=1
    print(t,'we killed bld/con to 5,8,11:',[(B['0','bld',x],B['0','con',x]) for x in(5,8,11)],'they:',[(B['1','bld',x],B['1','con',x]) for x in(5,8,11)],dict(by))
