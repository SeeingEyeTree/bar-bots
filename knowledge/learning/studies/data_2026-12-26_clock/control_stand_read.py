"""python .../control_stand_read.py <st.json> ...   and fs.json beside them"""
import sys,json,os,numpy as np
J=[r for p in sys.argv[1:] for r in json.load(open(p))]; O=[r for p in sys.argv[1:] for r in json.load(open(os.path.join(os.path.dirname(p),'fs.json')))]
who=lambda r:'user' if r['n'][0]=='u' and r['s']==0 else 'v5' if r['n'][0] in'vn' and r['s']==0 else 'opponents'; M=lambda k,a:float(np.median([r[k] for r in a]))
for t,lo,hi in(('behind',0,.8),('even',.8,1.25),('ahead',1.25,99)):
    for w in('user','v5','opponents'):
        a=[r for r in J if who(r)==w and lo<=r['m']/max(1,r['e'])<hi]
        if len(a)>4: print('%-6s %-9s %3d looks | we take / they take now %2d%% / %2d%%; from the best place %2d%% / %2d%%; net: now %+3d, all at the body %+3d, all in the middle %+3d, best %+3d | best place p %.2f side %+.2f (spread %.2f) | body p %.2f side %+.2f, %4.0f from the best, %2d%% of the army'%(t,w,len(a),*[100*np.mean([r[k] for r in a]) for k in('take','give','btake','bgive','now','there','mid','best')],M('p',a),M('lat',a),np.std([r['lat'] for r in a]),M('bp',a),M('blat',a),M('off',a),100*np.mean([r['bshare'] for r in a])))
print('fights between .3 and .8 of the way: whole army ratio, and what of each side is there (within 1,300) / within 20 s')
for t,lo,hi in(('behind',0,.8),('even',.8,1.25),('ahead',1.25,99)):
    for w in('user','v5','opponents'):
        a=[r for r in O if r['w']==w and r['v'][0][0] and r['v'][1][0] and lo<=r['v'][0][0]/r['v'][1][0]<hi]
        if len(a)>3: s=lambda i,k:100*np.mean([r['v'][i][k]/r['v'][i][0] for r in a]); print('%-6s %-9s %3d fights | ours there %2d%% (20 s: %2d%%), theirs %2d%% (%2d%%) | local ratio %.2f, killed/lost %.2f, won %2d%%'%(t,w,len(a),s(0,1),s(0,2),s(1,1),s(1,2),np.exp(np.mean([np.log((r['v'][0][1]+200)/(r['v'][1][1]+200)) for r in a])),sum(r['k'] for r in a)/max(1,sum(r['l'] for r in a)),100*np.mean([r['k']>r['l'] for r in a])))
