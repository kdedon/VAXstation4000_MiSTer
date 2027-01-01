# clocks between completions, by instruction and by why T4 was idle, from a build with extra prints
import os,sys,collections
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','tools'))
from vax_optable import OPTABLE
nm={}
for n,(c,s) in OPTABLE.items(): nm.setdefault(c,n)
a=collections.Counter(); prev='-'; byprev=collections.Counter()
why=collections.Counter(); total=0
for l in sys.stdin:
    if not l.startswith('W '): continue
    _,w,op,last=l.split(); total+=1
    a[w,nm.get(int(op,16),op)]+=1; why[w]+=1
print(total, dict(why.most_common()))
for k,v in a.most_common(45): print('%6d %s %s'%(v,*k))
