"""Writes test/calc_special_references.dart. Usage: python special.py OUTPUT"""
import mpmath as m
m.mp.dps=30
rows=[]
def r(name,f,*argsets):
    for a in argsets:
        v=f(*a); v=m.mpf(v.real) if hasattr(v,'real') else v
        rows.append((name,a,m.nstr(v,17)))
r('lgamma',m.loggamma,(0.1,),(1.5,),(10,),(123.4,))
r('gammaFn',m.gamma,(0.5,),(-1.5,),(3.7,),(150.5,))
r('digamma',m.digamma,(1,),(0.1,),(-2.3,),(50,))
r('gammaP',lambda a,x:m.gammainc(a,0,x,regularized=True),(0.5,0.1),(3,2),(10,30),(100,95))
r('gammaQ',lambda a,x:m.gammainc(a,x,regularized=True),(3,2),(10,30),(2,50))
r('upperGamma',lambda a,x:m.gammainc(a,x),(-0.5,0.7),(0,1),(0,3),(2.5,1),(-1.5,4))
r('erf',m.erf,(0.1,),(1.9,),(2.5,),(-1,))
r('erfc',m.erfc,(0.3,),(1,),(3,),(10,),(25,),(-1,))
r('erfi',m.erfi,(0.5,),(3,))
r('erfinv',m.erfinv,(0.1,),(0.9,),(0.999999,),(-0.5,))
r('normalQuantile',lambda p:-m.sqrt(2)*m.erfinv(1-2*m.mpf(p)),(0.975,),(1e-10,),(0.3,))
r('betaI',lambda x,a,b:m.betainc(a,b,0,x,regularized=True),(0.3,2,5),(0.9,0.5,0.5),(0.5,30,20))
r('expIntegralEi',m.ei,(0.1,),(1,),(20,),(50,),(-1,),(-10,),(0.37,))
r('sinIntegral',m.si,(0.5,),(2,),(5,),(100,),(-3,))
r('cosIntegral',m.ci,(0.5,),(2,),(5,),(100,))
r('sinhIntegral',m.shi,(0.5,),(5,),(30,))
r('coshIntegral',m.chi,(0.6,),(5,),(30,))
r('fresnelC',m.fresnelc,(0.5,),(1.7,),(2,),(10,),(100.3,))
r('fresnelS',m.fresnels,(0.5,),(1.7,),(2,),(10,),(100.3,))
r('besselJ',m.besselj,(0,1),(1,10),(5,2),(2.5,30),(50,40),(0,1000),(100,120),(-0.5,3),(20,0.5))
r('besselY',m.bessely,(0,1),(1,10),(5,2),(2.5,30),(0,0.001),(0,1000),(3.3,0.2),(1,2.197141326031017))
r('airyAi',m.airyai,(0,),(0.9,),(1,),(5,),(30,),(-2,),(-3.9,),(-5,),(-20,))
r('hurwitzZeta',lambda s,a:m.zeta(s,a),(3,0.5),(1.5,2),(2,10))
r('zetaFn',m.zeta,(2,),(3,),(0.5,),(-1,),(-3.5,),(1.01,),(-15,))
r('polylog',m.polylog,(2,0.3),(2,0.9),(2,-1),(3,-5),(1.5,0.8),(-2,0.7),(1,0.95),(4,0.99),(0.5,-3))
r('lambertW',lambda x,k:m.lambertw(x,k),(1,0),(-0.3,0),(1000,0),(-0.3,-1),(-0.01,-1),(1e-5,0),(-0.36,0))
import sys
o=open(sys.argv[1],'w')
o.write("// Reference values from mpmath 30-digit arithmetic (tool/calc_references/special.py).\nconst List<(String, List<double>, double)> specialReferences = [\n")
for n,a,v in rows: o.write(f"  ('{n}', [{', '.join(repr(float(x)) for x in a)}], {v if ('.' in v or 'e' in v) else v+'.0'}),\n")
o.write("];\n")
